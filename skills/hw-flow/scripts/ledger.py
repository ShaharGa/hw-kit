#!/usr/bin/env python3
"""Validation ledger: a pass only counts while the files it checked are unchanged.

Each check (lint, regress, holdout, mutation, equiv, timing...) is recorded with
its result and a SHA-256 of every file it depended on. When any of those files
changes, the check turns STALE and must re-run. `status --require` is the
close-out gate: a block is done only when every required check is PASS and none
is stale — no "it passed before the last edit".

usage:
  ledger.py run    NAME --deps PATH.. [--ledger L] -- CMD ARGS..   run CMD, record pass/fail by exit code
  ledger.py record NAME --result pass|fail --deps PATH.. [--note TXT] [--ledger L]
  ledger.py status [--require NAME..] [--ledger L]
PATH may be a file, a directory (all files under it) or a glob. Default ledger:
reports/ledger.json.
exit: run → the command's exit code · status → 0 all required PASS and fresh, 1 otherwise · 2 usage error
"""
import argparse, datetime, glob, hashlib, json, os, subprocess, sys

SKIP_DIRS = {".git", "__pycache__", "obj_dir", "simv.daidir", "csrc"}


def expand(paths):
    out = set()
    for p in paths:
        hits = glob.glob(p, recursive=True) or [p]
        for h in hits:
            if os.path.isdir(h):
                for root, dirs, files in os.walk(h):
                    dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
                    out.update(os.path.join(root, f) for f in files)
            elif os.path.isfile(h):
                out.add(h)
    return sorted(os.path.relpath(f) for f in out)


def digest(files):
    h = {}
    for f in files:
        with open(f, "rb") as fh:
            h[f] = hashlib.sha256(fh.read()).hexdigest()
    return h


def load(path):
    return json.load(open(path)) if os.path.exists(path) else {}


def save(path, led):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    json.dump(led, open(path, "w"), indent=1, sort_keys=True)


def record(a, result, note=""):
    files = expand(a.deps)
    if not files:
        print(f"ledger: no files match --deps {a.deps}", file=sys.stderr); sys.exit(2)
    led = load(a.ledger)
    led[a.name] = dict(result=result, deps=a.deps, hashes=digest(files), note=note,
                       time=datetime.datetime.now().strftime("%d/%m/%Y %H:%M"))
    save(a.ledger, led)
    print(f"ledger: {a.name} = {result.upper()} ({len(files)} files)")


def state(entry):
    now = expand(entry["deps"]); old = entry["hashes"]
    changed = [f for f in now if f not in old or digest([f])[f] != old[f]] + [f for f in old if f not in now]
    if changed:
        return "STALE", changed
    return entry["result"].upper(), []


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("run", "record"):
        p = sub.add_parser(name); p.add_argument("name")
        p.add_argument("--deps", nargs="+", required=True); p.add_argument("--ledger", default="reports/ledger.json")
        if name == "record":
            p.add_argument("--result", choices=["pass", "fail"], required=True); p.add_argument("--note", default="")
    p = sub.add_parser("status"); p.add_argument("--require", nargs="*", default=[])
    p.add_argument("--ledger", default="reports/ledger.json")
    argv = sys.argv[1:]; tail = []
    if "--" in argv:
        i = argv.index("--"); argv, tail = argv[:i], argv[i + 1:]
    a = ap.parse_args(argv)

    if a.cmd == "run":
        if not tail:
            print("ledger run: give the command after --", file=sys.stderr); sys.exit(2)
        rc = subprocess.run(tail).returncode
        record(a, "pass" if rc == 0 else "fail", note=" ".join(tail)[:200])
        sys.exit(rc)
    if a.cmd == "record":
        record(a, a.result, a.note); return

    led = load(a.ledger); bad = 0
    names = sorted(set(led) | set(a.require))
    for n in names:
        if n not in led:
            print(f"  MISSING  {n}"); bad += n in a.require; continue
        st, changed = state(led[n])
        req = n in a.require
        extra = f"  changed: {', '.join(changed[:4])}{' …' if len(changed) > 4 else ''}" if changed else ""
        print(f"  {st:8} {n:14} {led[n]['time']}{'' if req else '  (not required)'}{extra}")
        bad += req and st != "PASS"
    print(f"ledger: {'OK' if not bad else f'{bad} required check(s) not PASS'}")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
