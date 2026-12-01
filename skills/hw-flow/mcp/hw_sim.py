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

MCP Tasks (spec 2025-11-25, mcp >= 2 only): build / run / regress / wait accept the `task` param
(execution.taskSupport "optional"). The call returns CreateTaskResult at once; the task stays
"working" until the tool AND every job it queued finish, and tasks/result then returns the plain
call's content plus one more text block, the wait() digest of those jobs (for `wait` itself the
result is exactly the plain one). tasks/get, tasks/result (blocks), tasks/list, tasks/cancel
(also cancels the task's jobs; a cancelled `wait` task just stops waiting) and
notifications/tasks/status on every status change. Tasks are rows in the same database, bound
to this server process (= its one stdio client), kept until their ttl. Older protocol versions
never see any of it: no capability, no execution field, `task` ignored as the spec requires.
At 2026-07-28 (no initialize; tasks are the io.modelcontextprotocol/tasks extension, SEP-2663):
server/discover advertises capabilities.extensions["io.modelcontextprotocol/tasks"] = {}, and a
tools/call of build / run / regress / wait whose params._meta clientCapabilities declares the
extension is answered with CreateTaskResult (resultType "task"); a build cache hit is answered
directly. Then tasks/get (DetailedTask with `result` once completed), tasks/update (ack, no input
is ever needed) and tasks/cancel (ack; cancels the jobs). No notifications/tasks: clients poll.
A request without the declaration is served exactly as a plain call.
SDK hook: one Server.middleware (`_tasks_mw`). An Extension cannot do it: its tools/call
interceptor's return is sieved as a CallToolResult (a CreateTaskResult fails that), it cannot
touch the initialize capabilities or the tools/list entries, and it would advertise a bogus
`capabilities.extensions` entry. Lowlevel add_request_handler would need MCPServer's private
`_lowlevel_server`, and still not reach initialize / tools/list. Middleware sees the wire form of
every request and may short-circuit with its own result, so the whole feature lives in one place
and a request without `task` goes straight to call_next, unchanged.
Run: python3 hw_sim.py   (stdio; needs `pip install mcp`, mcp 1.x or 2.x)
State: $HW_SIM_STATE (default ~/.cache/hw-sim)/hw_sim.db, logs of builds in logs/.
"""
import asyncio
import contextlib
import contextvars
import datetime
import glob
import hashlib
import json
import os
import re
import secrets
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
_task_jobs = contextvars.ContextVar("task_jobs", default=None)  # list _submit records job ids in
_task_id = contextvars.ContextVar("task_id", default=None)      # MCP task this call runs as
_cancelled = set()              # MCP task ids cancelled in this process (wait() checks it)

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
CREATE TABLE IF NOT EXISTS tasks (
  id TEXT PRIMARY KEY, owner TEXT, tool TEXT, args TEXT, jobs TEXT, status TEXT, message TEXT,
  result TEXT, t_created REAL, t_updated REAL, ttl_ms INTEGER);
CREATE INDEX IF NOT EXISTS tasks_owner ON tasks(owner);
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
    if (rec := _task_jobs.get()) is not None:      # running as an MCP task: it ends with its jobs
        rec.append(jid)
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
def wait(ids: str, timeout_s: int = 50) -> str:
    """Block until the jobs finish (ids space-separated, "tag:<tag>" or "all"), then return results().
    Wakes on each completion event. Claude Code ends an MCP call after ~60 s, so the default returns
    after 50 s with a progress line ("progress: 80/160 done, 0 failed so far ...") — call wait again.
    For long regressions call regress/wait as an MCP task instead, when the client supports tasks."""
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
            with _dbc() as c:
                done, bad = c.execute(
                    f"SELECT COUNT(*), SUM(CASE WHEN verdict='FAIL' OR state='failed' THEN 1 ELSE 0 END) "
                    f"FROM jobs WHERE id IN ({','.join('?' * len(sel))}) AND t1 IS NOT NULL", sel).fetchone()
            return (f"progress: {done}/{len(sel)} done, {bad or 0} failed so far, {pending} pending — "
                    f"call wait({ids!r}) again (or results() for the finished ones)")
        if _task_id.get() in _cancelled:     # this wait is an MCP task the client cancelled
            return f"cancelled: {pending} still pending"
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
            "SELECT block, kind, COUNT(*) n, SUM(t1-t0) run, AVG(t0-t_sub) wavg, MAX(t0-t_sub) wmax, "
            "MIN(t_sub) first, MAX(t1) last, AVG(peak_mb) mem, "
            "MAX(peak_mb) mx, SUM(CASE WHEN verdict='FAIL' OR state='failed' THEN 1 ELSE 0 END) bad FROM jobs "
            "WHERE t_sub>? AND t1 IS NOT NULL GROUP BY block, kind ORDER BY run DESC", (t0,)).fetchall()
    if not rows:
        return "no finished jobs in the window"
    tot_run = sum(r["run"] or 0 for r in rows)
    out = [f"last {since_hours:g} h: {tot_run / 60:.1f} min of job time (summed over parallel jobs)"]
    out += [f"{r['block']:<14} {r['kind']:<5} jobs={r['n']:<4} job-time={(r['run'] or 0) / 60:6.1f}min "
            f"wall={((r['last'] or 0) - (r['first'] or 0)) / 60:5.1f}min queue-wait avg/max="
            f"{(r['wavg'] or 0):.0f}/{(r['wmax'] or 0):.0f}s mem avg/max={r['mem'] or 0:.0f}/{r['mx'] or 0}MB "
            f"fail={r['bad']}" for r in rows]
    return "\n".join(out)


# ---------------------------------------------------------------- MCP tasks (spec 2025-11-25)
TASK_VERSION = "2025-11-25"             # tasks exist in this revision only (2026 moved them out)
TASK_TOOLS = ("build", "run", "regress", "wait")
TASK_TTL_MS = (24 * 3600_000, 7 * 24 * 3600_000)   # default and maximum retention
POLL_MS = 2000
PAGE = 50
RELATED = "io.modelcontextprotocol/related-task"
TERMINAL = ("completed", "failed", "cancelled")
_OWNER = secrets.token_hex(8)           # tasks belong to this process = its one stdio client


def _iso(t):
    return datetime.datetime.fromtimestamp(t, datetime.timezone.utc).isoformat(timespec="milliseconds")[:-6] + "Z"


def _task_wire(r):
    d = {"taskId": r["id"], "status": r["status"], "createdAt": _iso(r["t_created"]),
         "lastUpdatedAt": _iso(r["t_updated"]), "ttl": r["ttl_ms"], "pollInterval": POLL_MS}
    if r["message"]:
        d["statusMessage"] = r["message"]
    return d


def _task_get(c, tid):
    """This server's unexpired task; expired ones (any owner) are deleted first. -32602 if none."""
    c.execute("DELETE FROM tasks WHERE t_created * 1000 + ttl_ms < ?", (time.time() * 1000,))
    r = c.execute("SELECT * FROM tasks WHERE id=? AND owner=?", (str(tid), _OWNER)).fetchone()
    if not r:
        raise MCPError(code=INVALID_PARAMS, message=f"unknown or expired task {tid!r}")
    return r


async def _send_status(session, r):
    try:                                 # optional per spec, so never let it fail a request
        await session.send_notification(TaskStatusNotification(params=_task_wire(r)))
    except Exception:
        pass


def _task_worker(tid, name, args, loop, session, version=TASK_VERSION, first=None):
    """Run one task in its own thread: the tool itself, then (build/run/regress) its jobs.
    version: wire revision of the stored result. first: a Future on `loop` resolved with
    (plain result, queued job ids) as soon as the tool returns, or None if it raised."""
    jobs = []
    _task_jobs.set(jobs)                 # _submit records the job ids this call queues
    _task_id.set(tid)
    modern = version != TASK_VERSION
    try:
        try:
            res = asyncio.run(mcp.call_tool(name, args))    # same conversion as a plain tools/call
            d = res.model_dump(by_alias=True, mode="json", exclude_none=True)
            if modern:
                d["resultType"] = "complete"
            d = _methods.serialize_server_result("tools/call", version, d)
        except BaseException:
            if first is not None:
                loop.call_soon_threadsafe(first.set_result, None)
            raise
        if first is not None:
            loop.call_soon_threadsafe(first.set_result, (json.loads(json.dumps(d)), list(jobs)))
        if jobs and not d.get("isError"):
            ids = " ".join(map(str, jobs))
            with _dbc() as c:
                c.execute("UPDATE tasks SET jobs=? WHERE id=?", (ids, tid))
            if tid in _cancelled:        # cancelled while the jobs were being queued
                cancel(ids)
            d["content"].append({"type": "text", "text": wait(ids, 10 ** 9)})
            if "result" in (d.get("structuredContent") or {}):      # keep it equal to the text
                d["structuredContent"]["result"] = "\n".join(c["text"] for c in d["content"])
        # 2026: a tool result with isError is still "completed"; "failed" is for JSON-RPC errors only
        out, st = {"result": d}, "failed" if d.get("isError") and not modern else "completed"
        msg = (d["content"][-1].get("text") or "").split("\n", 1)[0][:200] if d["content"] else ""
    except MCPError as e:                # JSON-RPC error: tasks/result must return it as is
        out, st, msg = {"error": e.error.model_dump(mode="json", exclude_none=True)}, "failed", e.message
    except Exception as e:               # what the plain path turns a tool exception into
        d = {"content": [{"type": "text", "text": str(e)}], "isError": True}
        out, st, msg = {"result": {**d, "resultType": "complete"} if modern else d}, \
            "completed" if modern else "failed", str(e)
    with _dbc() as c:                    # a cancelled task stays cancelled (spec)
        n = c.execute("UPDATE tasks SET status=?, message=?, result=?, t_updated=? WHERE id=? AND status='working'",
                      (st, msg[:200], json.dumps(out), time.time(), tid)).rowcount
        r = c.execute("SELECT * FROM tasks WHERE id=?", (tid,)).fetchone()
    with _cv:
        _cv.notify_all()                 # wakes tasks/result
    if n and r and session is not None:  # 2026: no notifications (polling via tasks/get)
        with contextlib.suppress(RuntimeError):         # loop gone: client disconnected
            asyncio.run_coroutine_threadsafe(_send_status(session, r), loop)


def _task_wait(tid):
    """Block until the task is terminal (tasks/result); woken by the worker's notify."""
    with _cv:
        while True:
            with _dbc() as c:
                r = _task_get(c, tid)
            if r["status"] in TERMINAL:
                return r
            _cv.wait(60.0)


# ---------------------------------------------------------------- MCP tasks extension (2026-07-28, SEP-2663)
EXT = "io.modelcontextprotocol/tasks"
EXT_VERSIONS = ("2026-07-28",)          # core tasks were removed here; the extension replaces them
CLIENT_CAPS = "io.modelcontextprotocol/clientCapabilities"
SERVER_INFO = "io.modelcontextprotocol/serverInfo"
MISSING_CAPABILITY = -32021


def _declares(p):
    """Whether this request's own _meta declares the tasks extension (the 2026 per-request capability)."""
    caps = (p.get("_meta") or {}).get(CLIENT_CAPS) if isinstance(p.get("_meta"), dict) else None
    ext = caps.get("extensions") if isinstance(caps, dict) else None
    return isinstance(ext, dict) and EXT in ext


def _ext_task(r, detailed=False):
    """Task (CreateTaskResult body) or, detailed, DetailedTask: + result / error by status."""
    d = {"taskId": r["id"], "status": r["status"], "createdAt": _iso(r["t_created"]),
         "lastUpdatedAt": _iso(r["t_updated"]), "ttlMs": r["ttl_ms"], "pollIntervalMs": POLL_MS}
    if r["message"]:
        d["statusMessage"] = r["message"]
    out = json.loads(r["result"]) if detailed and r["result"] else {}
    if r["status"] == "completed" and "result" in out:
        d["result"] = out["result"]
    elif r["status"] == "failed":
        d["error"] = out.get("error") or {"code": INTERNAL_ERROR, "message": r["message"] or "failed"}
    return d


def _stamped(d):
    """A short-circuited 2026 result owns its envelope: add the serverInfo _meta stamp the SDK adds."""
    with contextlib.suppress(Exception):
        d.setdefault("_meta", {})[SERVER_INFO] = mcp._lowlevel_server.server_info_stamp
    return d


async def _tasks_ext(ctx, call_next):
    """2026-07-28: advertise the extension on server/discover; for a request that declares it,
    answer build/run/regress/wait tools/call with a CreateTaskResult (a build cache hit is answered
    directly) and serve tasks/get, tasks/update, tasks/cancel. Everything else passes through."""
    m, p = ctx.method, ctx.params or {}
    if m == "server/discover":           # the SDK's own answer, plus the extension
        r = await call_next(ctx)
        if isinstance(r, dict):
            r.setdefault("capabilities", {}).setdefault("extensions", {})[EXT] = {}
        return r
    if m in ("tasks/get", "tasks/update", "tasks/cancel"):
        if not _declares(p):
            raise MCPError(code=MISSING_CAPABILITY, message=f"request does not declare the {EXT} extension capability")
        tid = p.get("taskId")
        if not isinstance(tid, str):
            raise MCPError(code=INVALID_PARAMS, message="taskId (string) required")
        with _dbc() as c:
            r = _task_get(c, tid)        # -32602 when unknown or expired
            if m == "tasks/cancel" and c.execute(
                    "UPDATE tasks SET status='cancelled', message='cancelled by client', t_updated=? "
                    "WHERE id=? AND status='working'", (time.time(), tid)).rowcount:
                _cancelled.add(tid)
                if r["jobs"]:
                    cancel(r["jobs"])    # SIGTERM to these jobs' process groups only
                with _cv:
                    _cv.notify_all()     # a `wait` task returns at once
        if m == "tasks/get":
            return _stamped({"resultType": "complete", **_ext_task(r, detailed=True)})
        if m == "tasks/update" and not isinstance(p.get("inputResponses"), dict):
            raise MCPError(code=INVALID_PARAMS, message="inputResponses (object) required")
        return _stamped({"resultType": "complete"})     # update: hw-sim never asks for input
    if m == "tools/call" and p.get("name") in TASK_TOOLS and isinstance(p.get("arguments") or {}, dict) \
            and _declares(p):
        name, args = p["name"], p.get("arguments") or {}
        tid, now, loop = secrets.token_urlsafe(16), time.time(), asyncio.get_running_loop()
        with _dbc() as c:                # durable before CreateTaskResult goes out
            c.execute("INSERT INTO tasks(id,owner,tool,args,status,t_created,t_updated,ttl_ms) "
                      "VALUES(?,?,?,?,'working',?,?,?)", (tid, _OWNER, name, json.dumps(args), now, now, TASK_TTL_MS[0]))
            r = c.execute("SELECT * FROM tasks WHERE id=?", (tid,)).fetchone()
        first = loop.create_future() if name == "build" else None
        threading.Thread(target=_task_worker, daemon=True,
                         args=(tid, name, args, loop, None, ctx.protocol_version, first)).start()
        if first is not None and (got := await first) is not None and not got[1]:
            with _dbc() as c:            # cache hit (or a build that queued nothing): plain answer
                c.execute("DELETE FROM tasks WHERE id=?", (tid,))
            return _stamped(got[0])
        return _stamped({"resultType": "task", **_ext_task(r)})
    return await call_next(ctx)


async def _tasks_mw(ctx, call_next):
    """Server.middleware: everything MCP Tasks needs; any other request passes through as is."""
    m, p = ctx.method, ctx.params or {}
    if os.environ.get("HW_SIM_TRACE") or os.path.exists(os.path.join(STATE, "trace.on")):  # diagnostics
        with open(os.path.join(STATE, "trace.log"), "a") as f:
            f.write(json.dumps({"t": time.time(), "pid": os.getpid(), "method": m,
                                "version": getattr(ctx, "protocol_version", None),
                                "params": {k: v for k, v in p.items() if k != "arguments"}}, default=str) + "\n")
    if m == "initialize":
        r = await call_next(ctx)
        if isinstance(r, dict) and r.get("protocolVersion") == TASK_VERSION:
            r["capabilities"]["tasks"] = {"list": {}, "cancel": {}, "requests": {"tools": {"call": {}}}}
        return r
    if ctx.protocol_version in EXT_VERSIONS:
        return await _tasks_ext(ctx, call_next)
    if ctx.protocol_version != TASK_VERSION:
        return await call_next(ctx)      # older peers: `task` is ignored by params validation
    if m == "tools/list":
        r = await call_next(ctx)
        for t in r.get("tools", []):
            if t["name"] in TASK_TOOLS:
                t["execution"] = {"taskSupport": "optional"}
        return r
    if m == "tools/call" and p.get("task") is not None:
        name, args, meta = p.get("name"), p.get("arguments") or {}, p["task"]
        if name not in TASK_TOOLS:       # taskSupport absent = forbidden: spec says -32601
            raise MCPError(code=METHOD_NOT_FOUND, message=f"tool {name!r} does not support tasks")
        if not isinstance(meta, dict) or not isinstance(args, dict):
            raise MCPError(code=INVALID_PARAMS, message="task and arguments must be objects")
        ttl = meta.get("ttl")
        ttl = min(ttl, TASK_TTL_MS[1]) if isinstance(ttl, int) and ttl > 0 else TASK_TTL_MS[0]
        tid, now = secrets.token_urlsafe(16), time.time()
        with _dbc() as c:
            c.execute("INSERT INTO tasks(id,owner,tool,args,status,t_created,t_updated,ttl_ms) "
                      "VALUES(?,?,?,?,'working',?,?,?)", (tid, _OWNER, name, json.dumps(args), now, now, ttl))
            r = c.execute("SELECT * FROM tasks WHERE id=?", (tid,)).fetchone()
        threading.Thread(target=_task_worker, daemon=True,
                         args=(tid, name, args, asyncio.get_running_loop(), ctx.session)).start()
        return {"task": _task_wire(r),
                "_meta": {"io.modelcontextprotocol/model-immediate-response": f"{name} started as task {tid}"}}
    if m in ("tasks/get", "tasks/result", "tasks/cancel"):
        tid = p.get("taskId")
        if not isinstance(tid, str):
            raise MCPError(code=INVALID_PARAMS, message="taskId (string) required")
        if m == "tasks/get":
            with _dbc() as c:
                return _task_wire(_task_get(c, tid))
        if m == "tasks/result":
            r = await anyio.to_thread.run_sync(_task_wait, tid, abandon_on_cancel=True)
            out = json.loads(r["result"]) if r["result"] else None
            if r["status"] == "cancelled" or out is None:
                out = {"result": {"content": [{"type": "text", "text": f"cancelled: {r['message']}"}],
                                  "isError": True}}
            if "error" in out:
                raise MCPError(**out["error"])
            return {**out["result"], "_meta": {RELATED: {"taskId": tid}}}
        with _dbc() as c:                # tasks/cancel
            r = _task_get(c, tid)
            n = c.execute("UPDATE tasks SET status='cancelled', message='cancelled by client', t_updated=? "
                          "WHERE id=? AND status='working'", (time.time(), tid)).rowcount
            if not n:
                raise MCPError(code=INVALID_PARAMS, message=f"task {tid} is already {r['status']}")
            r = c.execute("SELECT * FROM tasks WHERE id=?", (tid,)).fetchone()
        _cancelled.add(tid)
        if r["jobs"]:
            cancel(r["jobs"])            # SIGTERM to these jobs' process groups only
        with _cv:
            _cv.notify_all()             # a `wait` task returns at once
        await _send_status(ctx.session, r)
        return _task_wire(r)
    if m == "tasks/list":
        cur = p.get("cursor")
        if cur is not None and not (isinstance(cur, str) and cur.isdigit()):
            raise MCPError(code=INVALID_PARAMS, message="invalid cursor")
        with _dbc() as c:
            c.execute("DELETE FROM tasks WHERE t_created * 1000 + ttl_ms < ?", (time.time() * 1000,))
            rows = c.execute("SELECT rowid, * FROM tasks WHERE owner=? AND rowid>? ORDER BY rowid LIMIT ?",
                             (_OWNER, int(cur or 0), PAGE + 1)).fetchall()
        out = {"tasks": [_task_wire(r) for r in rows[:PAGE]]}
        if len(rows) > PAGE:
            out["nextCursor"] = str(rows[PAGE - 1]["rowid"])
        return out
    return await call_next(ctx)


try:                                    # mcp >= 2 with 2025-11-25 types: serve tasks
    import anyio
    from mcp.shared.exceptions import MCPError
    from mcp_types import INTERNAL_ERROR, INVALID_PARAMS, METHOD_NOT_FOUND, TaskStatusNotification
    from mcp_types import methods as _methods
    mcp.middleware.append(_tasks_mw)
except (ImportError, AttributeError):   # mcp 1.x: plain tools only
    pass

threading.Thread(target=_scheduler, daemon=True).start()

if __name__ == "__main__":
    mcp.run()
