#!/usr/bin/env python3
"""hw-sim MCP server — builds and simulations as a shared, memory-aware service.

Every agent submits builds and runs here instead of starting them itself. The server:
  * caches builds: a build is skipped when its command and every input file
    (filelists expanded recursively, plus `inputs`) are unchanged;
  * queues jobs and starts one only when its memory estimate fits in
    MemAvailable minus a reserve and a core is free — machine-wide: each agent runs
    its own server, and all of them share one SQLite database and decide admission
    inside one write transaction;
  * learns each job kind's memory from the median peak RSS of its recent runs;
  * keeps every job in the database (verdict, first-error signature, times, memory),
    so history, flaky tests, regression-vs-regression diffs and cost are queries;
  * returns compact results, never logs. `wait` blocks on an event (no model polling).

Tools: build, run, regress, wait, results, status, cancel, history, flaky, compare, cost_report.
Simulator-neutral: the caller gives the command (verilator, simctl.py, vcs...).
Run: python3 hw_sim.py   (stdio; needs `pip install mcp`, mcp 1.x or 2.x)
State: $HW_SIM_STATE (default ~/.cache/hw-sim)/hw_sim.db, logs of builds in logs/.
"""
import contextlib
import glob
import hashlib
import os
import re
import shlex
import signal
import sqlite3
import statistics
import subprocess
import sys
import threading
import time

try:                                    # mcp >= 2.0
    from mcp.server.mcpserver import MCPServer as _Server
except ImportError:                     # mcp 1.x
    from mcp.server.fastmcp import FastMCP as _Server

HERE = os.path.dirname(os.path.realpath(__file__))
SIM_SUMMARY = os.path.join(os.path.dirname(HERE), "scripts", "sim_summary.py")
STATE = os.path.expanduser(os.environ.get("HW_SIM_STATE", "~/.cache/hw-sim"))
DB = os.path.join(STATE, "hw_sim.db")
RESERVE_MB = int(os.environ.get("HW_SIM_RESERVE_MB", "1500"))   # never handed out
CORES = int(os.environ.get("HW_SIM_CORES", str(os.cpu_count() or 2)))
DEFAULT_MB = {"build": 4000, "run": 1000}
MAX_OUT = 4000
sys.dont_write_bytecode = True

mcp = _Server("hw-sim")
_cv = threading.Condition()     # notified on submit and on every completion in this process
_procs = {}                     # job id -> Popen (jobs started by this process)

SCHEMA = """
CREATE TABLE IF NOT EXISTS jobs (
  id INTEGER PRIMARY KEY, server INTEGER, kind TEXT, key TEXT, block TEXT, tag TEXT,
  test TEXT, seed INTEGER, cmd TEXT, cwd TEXT, log TEXT, out TEXT, digest TEXT,
  state TEXT, rc INTEGER, pid INTEGER, est_mb INTEGER, peak_mb INTEGER DEFAULT 0,
  t_sub REAL, t0 REAL, t1 REAL, verdict TEXT, signature TEXT, summary TEXT);
CREATE INDEX IF NOT EXISTS jobs_state ON jobs(state);
CREATE INDEX IF NOT EXISTS jobs_key ON jobs(key, state);
CREATE INDEX IF NOT EXISTS jobs_test ON jobs(block, test, seed);
CREATE TABLE IF NOT EXISTS stamps (out TEXT PRIMARY KEY, digest TEXT, t REAL);
"""


def _db():
    os.makedirs(STATE, exist_ok=True)
    c = sqlite3.connect(DB, timeout=60, isolation_level=None)
    c.row_factory = sqlite3.Row
    c.execute("PRAGMA journal_mode=WAL")
    c.execute("PRAGMA busy_timeout=60000")
    return c


@contextlib.contextmanager
def _dbc():
    c = _db()
    try:
        yield c
    finally:
        c.close()


with _dbc() as _c:
    _c.executescript(SCHEMA)


# ---------------------------------------------------------------- memory
def _avail_mb():
    with open("/proc/meminfo") as f:
        for ln in f:
            if ln.startswith("MemAvailable:"):
                return int(ln.split()[1]) // 1024
    return 0


def _tree_rss_mb(pid):
    """RSS of a process and all its descendants, in MB (parallel builds have many)."""
    kids = {}
    for d in os.listdir("/proc"):
        if d.isdigit():
            try:
                with open(f"/proc/{d}/stat") as f:
                    ppid = int(f.read().rsplit(")", 1)[1].split()[1])
                kids.setdefault(ppid, []).append(int(d))
            except (OSError, ValueError, IndexError):
                pass
    total, todo = 0, [pid]
    while todo:
        p = todo.pop()
        todo.extend(kids.get(p, []))
        try:
            with open(f"/proc/{p}/status") as f:
                for ln in f:
                    if ln.startswith("VmRSS:"):
                        total += int(ln.split()[1])
        except OSError:
            pass
    return total // 1024


def _alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except (OSError, TypeError):
        return False


def _estimate(c, kind, key):
    """Median peak of the last 7 finished jobs of this key, +15%; a default when unknown."""
    rows = [r[0] for r in c.execute(
        "SELECT peak_mb FROM jobs WHERE key=? AND state IN ('done','failed') AND peak_mb>0 "
        "ORDER BY id DESC LIMIT 7", (key,))]
    return int((statistics.median(rows) if rows else DEFAULT_MB[kind]) * 1.15)


# ---------------------------------------------------------------- build cache
def _filelist_files(path, seen):
    """Files named by a .f filelist, recursively (-f/-F, +incdir dirs' *.sv*)."""
    out = []
    if path in seen or not os.path.isfile(path):
        return out
    seen.add(path)
    base = os.path.dirname(path)
    toks = []
    with open(path, errors="replace") as f:
        for ln in f:
            toks += shlex.split(ln.split("//", 1)[0], comments=True)
    i = 0
    while i < len(toks):
        t = toks[i]
        if t in ("-f", "-F") and i + 1 < len(toks):
            sub = toks[i + 1]
            if not os.path.isabs(sub):
                sub = os.path.join(base, sub) if t == "-F" or not os.path.isfile(sub) else os.path.abspath(sub)
            out.append(sub)
            out += _filelist_files(sub, seen)
            i += 2
            continue
        if t.startswith("+incdir+"):
            for d in t[len("+incdir+"):].split("+"):
                d = d if os.path.isabs(d) else os.path.join(base, d)
                out += glob.glob(os.path.join(d, "*.sv*"))
        elif not t.startswith(("+", "-")):
            out.append(t if os.path.isabs(t) else os.path.join(base, t))
        i += 1
    return out


def _digest(cmd, cwd, inputs):
    files = set()
    toks = shlex.split(cmd)
    for i, t in enumerate(toks):
        if t in ("-f", "-F") and i + 1 < len(toks):
            fl = os.path.join(cwd, toks[i + 1])
            files.add(fl)
            files.update(_filelist_files(fl, set()))
    for pat in inputs:
        files.update(glob.glob(os.path.join(cwd, pat), recursive=True))
    h = hashlib.sha256(cmd.encode())
    for p in sorted(files):
        try:
            h.update(p.encode())
            with open(p, "rb") as f:
                h.update(hashlib.sha256(f.read()).digest())
        except OSError:
            h.update(b"missing")
    return h.hexdigest(), len(files)


# ---------------------------------------------------------------- jobs
def _submit(kind, name, cmd, cwd, log, **extra):
    block = name.split(":", 1)[0]
    with _dbc() as c:
        cur = c.execute(
            "INSERT INTO jobs(server,kind,key,block,tag,test,seed,cmd,cwd,log,out,digest,state,est_mb,t_sub) "
            "VALUES(?,?,?,?,?,?,?,?,?,?,?,?,'queued',?,?)",
            (os.getpid(), kind, f"{kind}:{name}", block, extra.get("tag"), extra.get("test"),
             extra.get("seed"), cmd, cwd, log, extra.get("out"), extra.get("digest"),
             _estimate(c, kind, f"{kind}:{name}"), time.time()))
        jid = cur.lastrowid
    with _cv:
        _cv.notify_all()
    return jid


def _reap_dead(c):
    """Running jobs whose server died (or whose process vanished) are marked lost."""
    for r in c.execute("SELECT id, pid, server FROM jobs WHERE state='running'").fetchall():
        if not _alive(r["pid"]) and r["id"] not in _procs and not _alive(r["server"]):
            c.execute("UPDATE jobs SET state='lost', t1=? WHERE id=?", (time.time(), r["id"]))


def _admit():
    """Start this server's queued jobs that fit. One write transaction = machine-wide lock."""
    started = False
    with _dbc() as c:
        c.execute("BEGIN IMMEDIATE")
        try:
            _reap_dead(c)
            for job in c.execute("SELECT * FROM jobs WHERE state='queued' AND server=? ORDER BY id",
                                 (os.getpid(),)).fetchall():
                run = c.execute("SELECT pid, est_mb FROM jobs WHERE state='running'").fetchall()
                promised = sum(max(r["est_mb"] - _tree_rss_mb(r["pid"]), 0) for r in run)
                fits = job["est_mb"] <= _avail_mb() - RESERVE_MB - promised and len(run) < CORES
                if not (fits or not run):          # an idle machine always starts one: no deadlock
                    break                          # keep FIFO order
                _start(c, job)
                started = True
            c.execute("COMMIT")
        except BaseException:
            c.execute("ROLLBACK")
            raise
    return started


def _start(c, job):
    os.makedirs(os.path.dirname(os.path.abspath(job["log"])) or ".", exist_ok=True)
    lf = open(job["log"], "w")
    p = subprocess.Popen(job["cmd"], shell=True, cwd=job["cwd"], stdout=lf,
                         stderr=subprocess.STDOUT, start_new_session=True)
    _procs[job["id"]] = p
    c.execute("UPDATE jobs SET state='running', pid=?, t0=? WHERE id=?", (p.pid, time.time(), job["id"]))
    threading.Thread(target=_watch, args=(job["id"], job["kind"], job["log"], job["out"],
                                          job["digest"], p, lf), daemon=True).start()


def _digest_log(log):
    """(verdict, signature, summary) from sim_summary.py; signature = first error, numbers masked."""
    if not os.path.isfile(log):
        return "FAIL", "no log", ""
    r = subprocess.run([sys.executable, "-I", SIM_SUMMARY, log], capture_output=True, text=True)
    s = (r.stdout + r.stderr).strip()
    verdict = "PASS" if s.split("\n", 1)[0].lstrip().upper().startswith("PASS") else "FAIL"
    sig = ""
    for ln in s.splitlines():
        if ln.strip().startswith("- "):
            sig = re.sub(r"0x[0-9a-fA-F]+|\d+", "N", ln.strip()[2:])[:160]
            break
    return verdict, sig, s


def _watch(jid, kind, log, out, digest, p, lf):
    peak = 0
    while True:
        try:
            p.wait(timeout=0.5)          # wakes immediately on exit; samples RSS meanwhile
            break
        except subprocess.TimeoutExpired:
            peak = max(peak, _tree_rss_mb(p.pid))
    lf.close()
    verdict = sig = summary = None
    if kind == "run":
        verdict, sig, summary = _digest_log(log)
        if p.returncode != 0:
            verdict = "FAIL"
    with _dbc() as c:
        st = c.execute("SELECT state FROM jobs WHERE id=?", (jid,)).fetchone()["state"]
        state = "cancelled" if st == "cancelling" else ("done" if p.returncode == 0 else "failed")
        c.execute("UPDATE jobs SET state=?, rc=?, t1=?, peak_mb=?, verdict=?, signature=?, summary=? WHERE id=?",
                  (state, p.returncode, time.time(), peak, verdict, sig, summary, jid))
        if kind == "build" and p.returncode == 0:
            c.execute("INSERT OR REPLACE INTO stamps VALUES(?,?,?)", (out, digest, time.time()))
    _procs.pop(jid, None)
    with _cv:
        _cv.notify_all()                 # wakes wait() and the scheduler at once


def _scheduler():
    """Event-driven: runs on submit/completion here; a slow tick catches other servers' completions."""
    while True:
        with _cv:
            _cv.wait(5.0)
        try:
            _admit()
        except sqlite3.Error:
            time.sleep(1)


# ---------------------------------------------------------------- formatting
def _cap(s):
    return s if len(s) <= MAX_OUT else s[:MAX_OUT] + f"\n… truncated ({len(s)} chars)"


def _line(r):
    now = time.time()
    run = ((r["t1"] or now) - r["t0"]) if r["t0"] else 0
    wait = ((r["t0"] or now) - r["t_sub"])
    v = f" {r['verdict']}" if r["verdict"] else ""
    return (f"{r['id']} {r['kind']} {r['key']} {r['state']}{v} rc={r['rc']} run={run:.0f}s "
            f"wait={wait:.0f}s peak={r['peak_mb']}MB")


def _ids(spec):
    with _dbc() as c:
        if spec.strip() == "all":
            return [r[0] for r in c.execute("SELECT id FROM jobs WHERE server=?", (os.getpid(),))]
        if spec.strip().startswith("tag:"):
            return [r[0] for r in c.execute("SELECT id FROM jobs WHERE tag=?", (spec.strip()[4:],))]
    return [int(x) for x in spec.replace(",", " ").split()]


# ---------------------------------------------------------------- tools
@mcp.tool()
def build(name: str, cmd: str, cwd: str, out: str, inputs: str = "") -> str:
    """Queue a build; skipped (cache hit) when cmd and every input file are unchanged.

    name: "<block>:<what>", e.g. "l1_dcache:uvm" — the memory-learning key.
    cmd: shell command run in cwd; filelists after -f/-F are expanded and hashed.
    out: build output dir or binary, relative to cwd (the cache key); inputs: extra globs to hash.
    Build once with coverage on and faults behind plusargs, not one build per fault.
    """
    digest, n = _digest(cmd, cwd, inputs.split())
    key_out = os.path.join(cwd, out)
    with _dbc() as c:
        row = c.execute("SELECT digest FROM stamps WHERE out=?", (key_out,)).fetchone()
    if row and row[0] == digest and os.path.exists(key_out):
        return f"cached: {out} up to date ({n} input files unchanged)"
    log = os.path.join(STATE, "logs", f"build_{re.sub(r'[^A-Za-z0-9]+', '_', name)}_{int(time.time())}.log")
    jid = _submit("build", name, cmd, cwd, log, out=key_out, digest=digest)
    return f"job {jid} queued ({n} input files hashed)"


@mcp.tool()
def run(name: str, cmd: str, cwd: str, log: str, test: str = "", seed: int = -1) -> str:
    """Queue one simulation. name: "<block>:<what>", e.g. "noc_router:uvm";
    log: output path relative to cwd. Returns the job id; then wait(id)."""
    jid = _submit("run", name, cmd, cwd, os.path.join(cwd, log), test=test or None,
                  seed=None if seed < 0 else seed)
    return f"job {jid} queued"


@mcp.tool()
def regress(name: str, cmd_template: str, cwd: str, tests: str, seeds: str, log_dir: str, tag: str = "") -> str:
    """Queue tests x seeds. cmd_template uses {test} and {seed}; tests space-separated; seeds "1-20"
    or "1 5 9". Logs <log_dir>/<test>_s<seed>.log. tag names the regression (default: time stamp)
    for results("tag:<tag>") and compare(). Returns the tag."""
    tag = tag or time.strftime("r%Y%m%d_%H%M%S")
    if re.fullmatch(r"\s*\d+\s*-\s*\d+\s*", seeds):
        a, b = (int(x) for x in seeds.split("-"))
        sl = range(a, b + 1)
    else:
        sl = [int(s) for s in seeds.split()]
    n = 0
    for t in tests.split():
        for s in sl:
            _submit("run", name, cmd_template.format(test=t, seed=s), cwd,
                    os.path.join(cwd, log_dir, f"{t}_s{s}.log"), tag=tag, test=t, seed=s)
            n += 1
    return f"{n} runs queued, tag={tag}"


@mcp.tool()
def wait(ids: str, timeout_s: int = 3600) -> str:
    """Block until the jobs finish (ids space-separated, "tag:<tag>" or "all"), then return results().
    One call, no model polling: it wakes on each completion event."""
    sel = _ids(ids)
    t_end = time.time() + timeout_s
    q = f"SELECT COUNT(*) FROM jobs WHERE id IN ({','.join('?' * len(sel))}) " \
        "AND state IN ('queued','running','cancelling')"
    while True:
        with _dbc() as c:
            pending = c.execute(q, sel).fetchone()[0] if sel else 0
        if not pending:
            return results(ids)
        left = t_end - time.time()
        if left <= 0:
            return f"timeout: {pending} still pending\n" + status()
        with _cv:
            _cv.wait(min(left, 10.0))       # completion here notifies at once; 10 s for other servers


@mcp.tool()
def results(ids: str) -> str:
    """Digest of jobs (ids, "tag:<tag>" or "all"): per-test pass table first, then each failure's
    sim_summary digest. Passing runs are one line each."""
    sel = _ids(ids)
    if not sel:
        return "no jobs"
    with _dbc() as c:
        rows = c.execute(f"SELECT * FROM jobs WHERE id IN ({','.join('?' * len(sel))}) ORDER BY id", sel).fetchall()
    per, out = {}, []
    for r in rows:
        if r["test"] and r["verdict"]:
            p = per.setdefault(r["test"], [0, 0, []])
            p[0] += r["verdict"] == "PASS"
            p[1] += 1
            if r["verdict"] != "PASS":
                p[2].append(r["seed"])
        out.append(_line(r))
        if r["verdict"] == "FAIL" or (len(rows) == 1 and r["summary"]):
            out.append("  " + (r["summary"] or "").replace("\n", "\n  "))
    table = [f"{t}: {p[0]}/{p[1]} pass" + (f", fail seeds {p[2]}" if p[2] else "") for t, p in per.items()]
    body = out if len(rows) <= 40 else [ln for ln in out if " FAIL" in ln or ln.startswith("  ")]
    return _cap("\n".join(table + body))


@mcp.tool()
def status() -> str:
    """Machine state and the queued/running jobs of every hw-sim server."""
    with _dbc() as c:
        rows = c.execute("SELECT * FROM jobs WHERE state IN ('queued','running','cancelling') ORDER BY id").fetchall()
    head = (f"MemAvailable {_avail_mb()} MB, reserve {RESERVE_MB} MB, cores {CORES}, "
            f"running {sum(r['state'] == 'running' for r in rows)}, queued {sum(r['state'] == 'queued' for r in rows)}")
    return _cap("\n".join([head] + [_line(r) for r in rows]))


@mcp.tool()
def cancel(ids: str) -> str:
    """Cancel queued or running jobs (ids or "tag:<tag>"). Signals only these jobs' process groups."""
    out = []
    with _dbc() as c:
        for jid in _ids(ids):
            r = c.execute("SELECT state, pid FROM jobs WHERE id=?", (jid,)).fetchone()
            if not r:
                continue
            if r["state"] == "queued":
                c.execute("UPDATE jobs SET state='cancelled' WHERE id=?", (jid,))
            elif r["state"] == "running":
                c.execute("UPDATE jobs SET state='cancelling' WHERE id=?", (jid,))
                try:
                    os.killpg(r["pid"], signal.SIGTERM)
                except OSError:
                    pass
            out.append(f"{jid} {r['state']} -> cancel")
    return "\n".join(out) or "nothing to cancel"


@mcp.tool()
def history(block: str, test: str = "", limit: int = 30) -> str:
    """Recent finished runs of a block (optionally one test): id, tag, seed, verdict, time, memory, signature."""
    q, a = "SELECT * FROM jobs WHERE block=? AND kind='run' AND verdict IS NOT NULL", [block]
    if test:
        q, a = q + " AND test=?", a + [test]
    with _dbc() as c:
        rows = c.execute(q + " ORDER BY id DESC LIMIT ?", a + [limit]).fetchall()
    return _cap("\n".join(f"{r['id']} {r['tag'] or '-'} {r['test']} s{r['seed']} {r['verdict']} "
                          f"{(r['t1'] or 0) - (r['t0'] or 0):.0f}s {r['peak_mb']}MB {r['signature'] or ''}"
                          for r in rows) or "no runs")


@mcp.tool()
def flaky(block: str = "") -> str:
    """Test+seed pairs that both passed and failed on the same command — flaky or nondeterministic."""
    q = ("SELECT block, test, seed, cmd, SUM(verdict='PASS') p, SUM(verdict='FAIL') f, "
         "GROUP_CONCAT(DISTINCT signature) s FROM jobs WHERE kind='run' AND verdict IS NOT NULL "
         + ("AND block=? " if block else "") + "GROUP BY block, test, seed, cmd HAVING p>0 AND f>0")
    with _dbc() as c:
        rows = c.execute(q, [block] if block else []).fetchall()
    return _cap("\n".join(f"{r['block']} {r['test']} s{r['seed']}: {r['p']} pass / {r['f']} fail — {r['s']}"
                          for r in rows) or "no flaky test/seed pairs")


@mcp.tool()
def compare(tag_a: str, tag_b: str) -> str:
    """Regression diff by test+seed: new failures (pass in A, fail in B), fixed ones, and signature changes."""
    with _dbc() as c:
        get = lambda t: {(r["test"], r["seed"]): r for r in c.execute(
            "SELECT test, seed, verdict, signature FROM jobs WHERE tag=? AND verdict IS NOT NULL", (t,))}
        a, b = get(tag_a), get(tag_b)
    new = [k for k in b if b[k]["verdict"] == "FAIL" and k in a and a[k]["verdict"] == "PASS"]
    fixed = [k for k in b if b[k]["verdict"] == "PASS" and k in a and a[k]["verdict"] == "FAIL"]
    changed = [k for k in b if k in a and a[k]["verdict"] == b[k]["verdict"] == "FAIL"
               and a[k]["signature"] != b[k]["signature"]]
    lines = [f"{tag_a}: {len(a)} runs, {tag_b}: {len(b)} runs, common {len(set(a) & set(b))}",
             f"new failures ({len(new)}): " + ", ".join(f"{t} s{s} [{b[(t, s)]['signature']}]" for t, s in new),
             f"fixed ({len(fixed)}): " + ", ".join(f"{t} s{s}" for t, s in fixed),
             f"failing with a different signature ({len(changed)}): " + ", ".join(f"{t} s{s}" for t, s in changed)]
    return _cap("\n".join(lines))


@mcp.tool()
def cost_report(since_hours: float = 24.0) -> str:
    """Where the machine time went: per block and kind — jobs, run time, queue wait, cache hits
    not counted (they never run), mean and max peak memory, failure count."""
    t0 = time.time() - since_hours * 3600
    with _dbc() as c:
        rows = c.execute(
            "SELECT block, kind, COUNT(*) n, SUM(t1-t0) run, SUM(t0-t_sub) wait, AVG(peak_mb) mem, "
            "MAX(peak_mb) mx, SUM(CASE WHEN verdict='FAIL' OR state='failed' THEN 1 ELSE 0 END) bad FROM jobs "
            "WHERE t_sub>? AND t1 IS NOT NULL GROUP BY block, kind ORDER BY run DESC", (t0,)).fetchall()
    if not rows:
        return "no finished jobs in the window"
    tot_run = sum(r["run"] or 0 for r in rows)
    out = [f"last {since_hours:g} h: {tot_run / 60:.1f} min of job time"]
    out += [f"{r['block']:<14} {r['kind']:<5} jobs={r['n']:<4} run={(r['run'] or 0) / 60:6.1f}min "
            f"wait={(r['wait'] or 0) / 60:6.1f}min mem avg/max={r['mem'] or 0:.0f}/{r['mx'] or 0}MB fail={r['bad']}"
            for r in rows]
    return "\n".join(out)


threading.Thread(target=_scheduler, daemon=True).start()

if __name__ == "__main__":
    mcp.run()
