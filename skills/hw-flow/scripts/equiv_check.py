#!/usr/bin/env python3
"""Formal equivalence of two RTL versions with Yosys (no commercial LEC/SEC).

Pass 1 matches registers by name (Yosys equiv_make/equiv_simple/equiv_induct):
proves identical or lightly edited designs fast. If that does not close, pass 2
builds a miter of gold vs gate and runs SAT temporal induction; register names
may differ there (it compares outputs, not state), so it covers regenerated RTL
(spec round trip), masked-block reconstructions and timing fixes.

Verdicts:
  EQUIVALENT      proven for all reachable states from the initial state (exit 0)
  NOT_EQUIVALENT  counterexample found within the step bound (exit 1)
  BOUNDED(K)      no counterexample in K cycles, induction did not close (exit 3)
                  — strong evidence, not a proof; raise --steps or add --reset
  TIMEOUT         no verdict within --timeout seconds (exit 4) — wide multipliers
                  and dividers are hard for SAT; check those by simulation instead
  ERROR           tool or input problem (exit 2)

Initial state: all flops start at zero in both designs (-set-init-zero); with
--reset R the reset input is asserted in cycle 1 so both designs start from
their reset values. Purely combinational designs are proven at step 1.

usage: equiv_check.py --top T --gold G.v [G2.v ...] --gate R.v [R2.v ...]
                      [--extra lib.v ...] [--reset rst_n --reset-active 0]
                      [--steps 20] [-I dir] [-D NAME[=v]] [--frontend auto|verilog|slang]
"""
import argparse, os, re, shutil, subprocess, sys

PREP = "prep -top {top}; flatten; memory_map; opt -fast; async2sync; dffunmap"


def read_cmd(files, a, frontend):
    if frontend == "slang":
        opts = " ".join([f"-I {i}" for i in a.I] + [f"-D {d}" for d in a.D])
        return f"read_slang -j 1 {opts} --top {a.top} {' '.join(files)}"
    opts = " ".join([f"-I{i}" for i in a.I] + [f"-D{d}" for d in a.D])
    return f"read_verilog -sv {opts} {' '.join(files)}"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--top", required=True)
    ap.add_argument("--gold", nargs="+", required=True)
    ap.add_argument("--gate", nargs="+", required=True)
    ap.add_argument("--extra", nargs="*", default=[], help="files read on both sides (e.g. lib.v, packages)")
    ap.add_argument("--reset", help="reset input asserted in cycle 1")
    ap.add_argument("--reset-active", type=int, default=0, choices=[0, 1], help="reset level (default 0 = active low)")
    ap.add_argument("--steps", type=int, default=20, help="max induction length / bound (default 20)")
    ap.add_argument("-I", action="append", default=[])
    ap.add_argument("-D", action="append", default=[])
    ap.add_argument("--frontend", choices=["auto", "verilog", "slang"], default="auto")
    ap.add_argument("--timeout", type=int, default=300, help="seconds before giving up (default 300)")
    ap.add_argument("-v", "--verbose", action="store_true", help="print the yosys log tail")
    a = ap.parse_args()

    allf = a.gold + a.gate + a.extra
    for f in allf:
        if not os.path.isfile(f):
            print(f"ERROR: no such file {f}"); sys.exit(2)
    frontend = a.frontend
    if frontend == "auto":
        frontend = "slang" if shutil.which("yowasp-yosys") and any(f.endswith((".sv", ".svh")) for f in allf) else "verilog"
    tool = "yowasp-yosys" if frontend == "slang" else "yosys"
    if not shutil.which(tool):
        print(f"ERROR: {tool} not on PATH" + (" (pip install yowasp-yosys)" if frontend == "slang" else "")); sys.exit(2)

    # yowasp (WebAssembly) only sees the tree under its cwd: run from the common root, relative paths
    root = os.path.commonpath([os.path.dirname(os.path.abspath(f)) for f in allf] + [os.path.abspath(i) for i in a.I])
    rel = lambda fs: [os.path.relpath(os.path.abspath(f), root) for f in fs]
    a.I = rel(a.I)
    gold, gate, extra = rel(a.gold), rel(a.gate), rel(a.extra)

    prep = PREP.format(top=a.top)
    load = [read_cmd(extra + gold, a, frontend), prep, f"rename {a.top} gold", "design -stash gold",
            read_cmd(extra + gate, a, frontend), prep, f"rename {a.top} gate", "design -stash gate",
            "design -copy-from gold -as gold gold", "design -copy-from gate -as gate gate"]
    p1 = "; ".join(load + ["equiv_make gold gate eq", "hierarchy -top eq",
                           f"equiv_simple -seq {a.steps}", f"equiv_induct -seq {a.steps}", "equiv_status -assert"])
    try:
        r1 = subprocess.run([tool, "-q", "-p", p1], cwd=root, capture_output=True, text=True,
                            timeout=max(10, a.timeout // 3))
        if r1.returncode == 0:
            print(f"EQUIVALENT ({a.top})"); sys.exit(0)
    except subprocess.TimeoutExpired:
        pass
    sat = f"sat -verify -tempinduct -prove trigger 0 -set-init-zero -seq 1 -maxsteps {a.steps}"
    if a.reset:
        sat += f" -set-at 1 in_{a.reset} {a.reset_active}"
    script = "; ".join(load + [
        "miter -equiv -flatten -make_outputs -ignore_gold_x gold gate miter", "hierarchy -top miter",
        f"{sat} miter",
    ])
    logname = f".equiv_check_{os.getpid()}.log"           # inside root: yowasp can only write there
    logpath = os.path.join(root, logname)
    try:
        r = subprocess.run([tool, "-q", "-l", logname, "-p", script], cwd=root,
                           capture_output=True, text=True, timeout=a.timeout)
        out = r.stdout + r.stderr
    except subprocess.TimeoutExpired:
        if os.path.exists(logpath): os.remove(logpath)
        print(f"TIMEOUT ({a.top}): no verdict in {a.timeout}s"); sys.exit(4)
    log = (open(logpath, errors="replace").read() if os.path.exists(logpath) else "") + out
    if os.path.exists(logpath): os.remove(logpath)
    if a.verbose:
        print("\n".join(log.splitlines()[-40:]))

    if "Induction step proven: SUCCESS" in log or re.search(r"SAT proof finished - no model found: SUCCESS", log):
        print(f"EQUIVALENT ({a.top})"); sys.exit(0)
    if "model found for base case: FAIL" in log or "SAT proof finished - model found: FAIL" in log:
        step = re.findall(r"Base case for induction length (\d+) proven", log)
        at = int(step[-1]) + 1 if step else 1
        print(f"NOT_EQUIVALENT ({a.top}): outputs differ at cycle {at} from the initial state (-v for the trace)")
        sys.exit(1)
    if "Reached maximum number of time steps" in log:
        print(f"BOUNDED({a.steps}) ({a.top}): no counterexample in {a.steps} cycles; induction did not close")
        sys.exit(3)
    err = [l for l in log.splitlines() if "ERROR" in l]
    print("ERROR: " + (err[0].strip() if err else log.strip()[-300:])); sys.exit(2)


if __name__ == "__main__":
    main()
