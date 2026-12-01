#!/usr/bin/env python3
"""Compact SystemVerilog lint/elaboration with slang.

Runs the slang driver (the `slang` binary if on PATH, else pyslang) and prints
a context-friendly report: diagnostics from excluded library dirs (UVM, VIP)
are counted but hidden, each diagnostic is trimmed, and output is capped.

usage: slang_check.py [--exclude DIR]... [--max N] [--full] -- <slang args>
  e.g. slang_check.py --exclude $UVM_HOME -- -f rtl.f --top my_top -Wextra
exit:  0 no errors, 1 errors, 2 tool/usage failure
"""
import os, re, shutil, subprocess, sys

def run_driver(args):
    exe = shutil.which("slang")
    if exe:
        cmd = [exe, *args]
    else:
        try:
            import pyslang  # noqa: F401
        except ImportError:
            sys.exit("slang_check: neither `slang` nor pyslang found (pip install pyslang)")
        cmd = [sys.executable, "-I", os.path.abspath(__file__), "--raw", *args]
    p = subprocess.run(cmd, capture_output=True, text=True)
    return p.returncode, p.stdout + p.stderr

def raw(args):
    import shlex, pyslang
    D = pyslang.driver
    d = D.Driver(); d.addStandardArgs()
    if not d.parseCommandLine(shlex.join(["slang", *args]), D.CommandLineOptions()):
        sys.exit(2)
    if not d.processOptions() or not d.parseAllSources():
        sys.exit(2)
    sys.exit(0 if d.runFullCompilation(False) else 1)

HDR = re.compile(r"^(?P<file>[^\s:][^:]*):(?P<line>\d+):(?P<col>\d+): (?P<sev>error|warning|fatal|note): ")

def main():
    a = sys.argv[1:]
    if a and a[0] == "--raw":
        raw(a[1:])
    excl, mx, full = [], 20, False
    while a and a[0] != "--":
        o = a.pop(0)
        if o == "--exclude": excl.append(os.path.abspath(a.pop(0)))
        elif o == "--max": mx = int(a.pop(0))
        elif o == "--full": full = True
        else: sys.exit(__doc__)
    if not a: sys.exit(__doc__)
    rc, out = run_driver(a[1:])
    if full:
        print(out); sys.exit(rc)
    if "Build failed" not in out and "Build succeeded" not in out:
        print(out.strip()[-2000:] or "slang produced no output")
        print("slang: driver/usage failure"); sys.exit(2)
    blocks, cur = [], None
    for ln in out.splitlines():
        m = HDR.match(ln)
        if m and m["sev"] != "note":
            cur = [m, [ln]]; blocks.append(cur)
        elif cur and ln.strip() and not ln.startswith(("Top level", "Build ")):
            if not ln.startswith("in file included"):
                cur[1].append(ln)
    shown = hidden = errs = warns = 0
    for m, lines in blocks:
        is_err = m["sev"] in ("error", "fatal")
        errs += is_err; warns += not is_err
        if any(os.path.abspath(m["file"]).startswith(e) for e in excl):
            hidden += 1; continue
        if shown < mx:
            print("\n".join(lines[:3])); shown += 1
    rest = len(blocks) - hidden - shown
    if rest > 0: print(f"... {rest} more (raise --max or use --full)")
    print(f"slang: {errs} errors, {warns} warnings ({hidden} in excluded dirs)")
    sys.exit(1 if errs or "Build failed" in out else 0)

if __name__ == "__main__":
    main()
