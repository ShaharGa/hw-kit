#!/usr/bin/env python3
"""Condense one or more simulation logs (UVM or plain SV) into a short verdict.

Prints per log: PASS/FAIL, test name, seed, UVM severity counts, the first N
distinct errors (deduplicated by ID+message shape), and the simulation end time.
Works on Questa, VCS, Xcelium, Riviera, and Verilator output. VCS concurrent
assertion failures ("started at ... failed at") count as errors; licence or
tool crashes print INFRA instead of FAIL so they are not triaged as bugs.

usage: sim_summary.py [--first N] LOG [LOG ...]
exit:  0 all passed, 1 any failed
"""
import re, sys

SEV  = re.compile(r"^(?:#\s*)?(UVM_(?:INFO|WARNING|ERROR|FATAL))\b(.*)")
CNT  = re.compile(r"^(?:#\s*)?(UVM_(?:WARNING|ERROR|FATAL))\s*:\s*(\d+)\s*$")
TEST = re.compile(r"Running test\s+(\S+)")
SEED = re.compile(r"(?:sv_seed|ntb_random_seed|svseed|random seed used|seed)\s*[=: ]\s*(-?\d+)", re.I)
# VCS concurrent assertion failure: "file.sv", 42: tb_top.u_dut.a_x: started at 100ns failed at 110ns
VCS_ASSERT = re.compile(r'^"[^"]+",\s*\d+:\s*\S+:\s*started at .*\bfailed at\b')
# Infrastructure, not a DUT/TB bug: license, missing executable, crashed tool
INFRA = re.compile(r"Failed to obtain .*licen|licen[cs]e .*(?:not available|checkout failed|denied)|"
                   r"Error-\[LICENSE|No such file or directory: .*simv|Segmentation fault|core dumped", re.I)
SVERR = re.compile(r"^(?:#\s*)?(?:\*\*\s*)?(Error|Fatal|%Error|Assertion failed|Offending)\b.*", re.I)
TIME = re.compile(r"@\s*(\d+(?:\.\d+)?\s*\w*s)\b")

def shape(msg):
    return re.sub(r"0x[0-9a-fA-F]+|\d+", "#", msg)[:160]

def summarize(path, first):
    counts, final_counts, errs, seen = {}, {}, [], set()
    test = seed = last_t = None
    sv_errs = 0
    infra = None
    try:
        lines = open(path, errors="replace").read().splitlines()
    except OSError as e:
        print(f"{path}: cannot read ({e})"); return False
    for ln in lines:
        if (m := CNT.match(ln)):
            final_counts[m[1]] = int(m[2]); continue
        if test is None and (m := TEST.search(ln)): test = m[1].rstrip('.')
        if seed is None and (m := SEED.search(ln)): seed = m[1]
        if (m := TIME.search(ln)): last_t = m[1]
        m = SEV.match(ln)
        if m:
            counts[m[1]] = counts.get(m[1], 0) + 1
            if m[1] in ("UVM_ERROR", "UVM_FATAL"):
                k = shape(m[2])
                if k not in seen:
                    seen.add(k); errs.append(ln.strip()[:240])
        elif infra is None and INFRA.search(ln):
            infra = ln.strip()[:200]
        elif SVERR.match(ln) or VCS_ASSERT.match(ln):
            sv_errs += 1
            k = shape(ln)
            if k not in seen:
                seen.add(k); errs.append(ln.strip()[:240])
    c = final_counts or counts
    nerr = c.get("UVM_ERROR", 0) + c.get("UVM_FATAL", 0) + sv_errs   # non-UVM errors/assertions count too
    ok = nerr == 0 and bool(lines) and infra is None
    if infra:
        print(f"INFRA {path}  tool/licence problem, not a design failure: {infra}")
        return False
    print(f"{'PASS' if ok else 'FAIL'}  {path}  test={test or '?'} seed={seed or '?'} end={last_t or '?'}")
    print(f"      warnings={c.get('UVM_WARNING', 0)} errors={c.get('UVM_ERROR', 0)} fatals={c.get('UVM_FATAL', 0)}"
          f" sim_errors={sv_errs} distinct_failures={len(errs)}")
    for e in errs[:first]:
        print(f"      - {e}")
    if len(errs) > first:
        print(f"      ... {len(errs) - first} more distinct failures")
    return ok

def main():
    a = sys.argv[1:]; first = 3
    if a[:1] == ["--first"]: first = int(a[1]); a = a[2:]
    if not a: sys.exit(__doc__)
    results = [summarize(p, first) for p in a]
    if len(results) > 1:
        print(f"TOTAL {sum(results)}/{len(results)} passed")
    sys.exit(0 if all(results) else 1)

if __name__ == "__main__":
    main()
