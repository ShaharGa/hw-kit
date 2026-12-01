#!/usr/bin/env python3
"""simctl.py — one simulator interface for the whole flow (Verilator, Synopsys VCS + Verdi).

Agents call the same commands whatever simulator the project uses; the backend
is chosen by --sim, else $HW_SIM, else auto (vcs if on PATH, otherwise verilator).

  simctl.py [--sim vcs|verilator] [--out DIR] [--dry-run] compile -f tb.f --top tb_top
            [--uvm] [--cov] [--cov-scope tb_top.u_dut] [--waves] [-D NAME[=V]] [--cflags ...]
  simctl.py run     --test T --seed N [--reqs reqs.txt] [--waves] [--plusarg +X=1 ...]
  simctl.py regress --tests a,b --seeds 30 [--seed-base 1] [-j 4] [--reqs reqs.txt] [--rtl rtl/blk]
  simctl.py waves   --test T --seed N          # re-run one seed with waves, print the viewer command
  simctl.py trace   --file waves.(vcd|fsdb) --signals u_dut.state_q,u_dut.busy [--from 100] [--to 900]

Outputs (under --out, default build/<sim>):
  compile.log, simctl.json (compile settings reused by run/regress)
  runs/<test>_s<seed>/sim.log, req_cov.txt, coverage (cov.dat / VCS cov.vdb test), waves.*
regress prints sim_summary.py totals and, with coverage compiled in, merges it
(VCS: urg; Verilator: the .dat files) and runs cov_report.py — functional and
code coverage reported separately.

VCS/Verdi notes: compile is one step (vcs ... -o simv). --waves adds -kdb -lca
-debug_access+all and +define+FSDB (the TB dumps FSDB via $fsdbDumpvars);
open with `verdi -ssf <fsdb> -dbdir <out>/simv.daidir`. Coverage: -cm
line+cond+fsm+tgl+branch+assert into <out>/cov.vdb, one -cm_name per seed,
scoped to the DUT with -cm_hier (+tree <scope>). FSDB traces for agents come
from Verdi's fsdbreport (text), so a failing seed can be read without a GUI.
Exit: compile/run pass the simulator's code; regress 0 all passed, 1 failures.
"""
import argparse
import concurrent.futures as cf
import json
import os
import re
import shlex
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.normpath(os.path.join(HERE, '..', '..', 'uvm-verification', 'assets'))
VCS_CM = 'line+cond+fsm+tgl+branch+assert'


def pick_sim(arg):
    sim = arg or os.environ.get('HW_SIM') or ('vcs' if shutil.which('vcs') else 'verilator')
    if sim not in ('vcs', 'verilator'):
        sys.exit(f'simctl: unsupported simulator {sim!r} (vcs, verilator)')
    return sim


def sh(cmd, a, cwd=None, log=None):
    """Run (or print with --dry-run) one command; tee nothing, keep logs in files."""
    line = ' '.join(shlex.quote(c) for c in cmd)
    if a.dry_run:
        print(f'[dry-run]{" (cd " + cwd + ")" if cwd else ""} {line}')
        return 0
    if not shutil.which(cmd[0]) and not os.path.exists(cmd[0]):
        print(f'simctl: {cmd[0]} not found on PATH', file=sys.stderr)
        return 127
    with open(log, 'w') if log else open(os.devnull, 'w') as lf:
        p = subprocess.run(cmd, cwd=cwd, stdout=lf if log else None, stderr=subprocess.STDOUT if log else None)
    return p.returncode


def state_path(a):
    return os.path.join(a.out, 'simctl.json')


def load_state(a):
    try:
        return json.load(open(state_path(a)))
    except OSError:
        if a.dry_run:
            return {'sim': a.sim, 'top': 'tb_top', 'cov': True, 'waves': True, 'uvm': True}
        sys.exit(f'simctl: no {state_path(a)} — run compile first')


# ---------------------------------------------------------------- compile
def compile_cmd(a):
    out = os.path.abspath(a.out)
    defs = [f'+define+{d}' for d in a.D]
    flists = sum([['-f', os.path.abspath(f)] for f in a.f], [])
    if a.sim == 'vcs':
        cmd = ['vcs', '-full64', '-sverilog', '-timescale=1ns/1ps', '-o', f'{out}/simv',
               f'-Mdir={out}/csrc', '-l', f'{out}/compile.log', '-top', a.top] + flists + defs
        if a.uvm:
            cmd += ['-ntb_opts', 'uvm-1.2']
        if a.cov:
            cmd += ['-cm', VCS_CM, '-cm_dir', f'{out}/cov.vdb']
            if a.cov_scope:
                cfg = f'{out}/cm_hier.cfg'
                if not a.dry_run:
                    with open(cfg, 'w') as f:
                        f.write(''.join(f'+tree {s}\n' for s in a.cov_scope))
                cmd += ['-cm_hier', cfg]
        if a.waves:
            cmd += ['-kdb', '-lca', '-debug_access+all', '+define+FSDB']
        return cmd, None
    # verilator
    if a.uvm:
        sys.exit('simctl: UVM needs VCS (Verilator 5.x UVM support is partial); use --sim vcs, '
                 'or a plain SV testbench on Verilator')
    cmd = ['verilator', '--cc', '--exe', '--build', '--timing', '-Wno-fatal', '-Wno-lint', '-Wno-style',
           '--top-module', a.top, '-Mdir', f'{out}/obj', '-o', 'sim',
           '-CFLAGS', f'-DVM_TOP=V{a.top} -DVM_TOP_HEADER=\\"V{a.top}.h\\"',
           os.path.join(ASSETS, 'verilator_cov_main.cpp')] + flists + [f'-D{d}' for d in a.D]
    if a.cov:
        cmd += ['--coverage-line', '--coverage-toggle', '--coverage-user']
    if a.waves:
        cmd += ['--trace', '--trace-structs']
    for c in a.cflags:
        cmd += ['-CFLAGS', c]
    return cmd, f'{out}/compile.log'


def do_compile(a):
    if not a.dry_run:
        os.makedirs(a.out, exist_ok=True)
    cmd, log = compile_cmd(a)
    rc = sh(cmd, a, log=log)
    st = {'sim': a.sim, 'top': a.top, 'cov': a.cov, 'waves': a.waves, 'uvm': a.uvm,
          'cov_scope': a.cov_scope, 'out': os.path.abspath(a.out)}
    if not a.dry_run:
        json.dump(st, open(state_path(a), 'w'), indent=1)
        print(f'compile {"OK" if rc == 0 else "FAILED (rc=%d)" % rc} [{a.sim}] log: {a.out}/compile.log')
        if rc:
            subprocess.run([sys.executable, os.path.join(HERE, 'sim_summary.py'), '--first', '5',
                            f'{a.out}/compile.log'])
    return rc


# ---------------------------------------------------------------- run
def run_cmd(a, st, test, seed, waves, run_dir):
    out = st['out'] if not a.dry_run else os.path.abspath(a.out)
    plus = [f'+REQ_COV_FILE={run_dir}/req_cov.txt'] + list(a.plusarg)
    if test:
        plus.append(f'+UVM_TESTNAME={test}' if st.get('uvm') else f'+TEST={test}')
    if a.reqs:
        plus.append(f'+REQ_LIST={os.path.abspath(a.reqs)}')
    if waves:
        plus += ['+WAVES', f'+WAVES_FILE={run_dir}/waves']
    if st['sim'] == 'vcs':
        cmd = [f'{out}/simv', f'+ntb_random_seed={seed}', '-l', f'{run_dir}/sim.log'] + plus
        if st.get('cov'):
            cmd += ['-cm', VCS_CM, '-cm_dir', f'{out}/cov.vdb', '-cm_name', f'{test or "run"}_s{seed}']
        return cmd, None
    cmd = [f'{out}/obj/sim', f'+verilator+seed+{seed}', '+verilator+rand+reset+2', f'+seed={seed}'] + plus
    if st.get('cov'):
        cmd.append(f'+cov_file={run_dir}/cov.dat')
    return cmd, f'{run_dir}/sim.log'


def one_run(a, st, test, seed, waves=False):
    run_dir = os.path.abspath(os.path.join(a.out, 'runs', f'{test or "run"}_s{seed}'))
    if waves and not st.get('waves'):
        print('simctl: compiled without --waves; recompile with --waves for wave dumps', file=sys.stderr)
    if not a.dry_run:
        os.makedirs(run_dir, exist_ok=True)
    cmd, log = run_cmd(a, st, test, seed, waves, run_dir)
    rc = sh(cmd, a, cwd=run_dir, log=log)
    return rc, f'{run_dir}/sim.log', run_dir


def summary(logs, first=3):
    return subprocess.run([sys.executable, os.path.join(HERE, 'sim_summary.py'), '--first', str(first)] + logs).returncode


def do_run(a):
    st = load_state(a)
    rc, log, _ = one_run(a, st, a.test, a.seed, a.waves)
    if not a.dry_run:
        summary([log])
    return rc


def do_waves(a):
    st = load_state(a)
    rc, log, run_dir = one_run(a, st, a.test, a.seed, True)
    out = st.get('out', os.path.abspath(a.out))
    if st['sim'] == 'vcs':
        print(f'view:  verdi -ssf {run_dir}/waves.fsdb -dbdir {out}/simv.daidir &')
        print(f'text:  simctl.py trace --file {run_dir}/waves.fsdb --signals <hier.sig,...> --from <t> --to <t>')
    else:
        print(f'view:  gtkwave {run_dir}/waves.vcd &')
        print(f'text:  simctl.py trace --file {run_dir}/waves.vcd --signals <hier.sig,...> --from <t> --to <t>')
    return rc


# ---------------------------------------------------------------- regress
def do_regress(a):
    st = load_state(a)
    tests = [t for t in a.tests.split(',') if t] if a.tests else ['']
    jobs = [(t, a.seed_base + i) for t in tests for i in range(a.seeds)]
    logs, rcs = [], []
    with cf.ThreadPoolExecutor(max_workers=max(1, a.j)) as ex:
        for rc, log, _ in ex.map(lambda tj: one_run(a, st, tj[0], tj[1]), jobs):
            logs.append(log)
            rcs.append(rc)
    if a.dry_run:
        return 0
    ok = summary(logs, 1) == 0
    out = st['out']
    if st.get('cov'):
        req_cov = [os.path.join(os.path.dirname(l), 'req_cov.txt') for l in logs]
        req_cov = [f for f in req_cov if os.path.exists(f)]
        cr = [sys.executable, os.path.join(HERE, 'cov_report.py'), '--md', f'{out}/coverage.md',
              '--json', f'{out}/coverage.json']
        if a.reqs:
            cr += ['--reqs', a.reqs]
        if req_cov:
            cr += ['--req-cov'] + req_cov
        if st['sim'] == 'vcs':
            if sh(['urg', '-full64', '-dir', f'{out}/cov.vdb', '-format', 'text', '-report', f'{out}/urgReport'],
                  a, log=f'{out}/urg.log') == 0:
                cr += ['--urg', f'{out}/urgReport'] + (['--urg-scope', st['cov_scope'][0]] if st.get('cov_scope') else [])
        else:
            dats = [os.path.join(os.path.dirname(l), 'cov.dat') for l in logs]
            cr += ['--vl-cov'] + [d for d in dats if os.path.exists(d)]
            if a.rtl:
                cr += ['--rtl'] + a.rtl
        cr += sum([['--min', m] for m in a.min], [])
        if req_cov or a.reqs:
            subprocess.run(cr)
            print(f'coverage report: {out}/coverage.md')
    return 0 if ok and all(r == 0 for r in rcs) else 1


# ---------------------------------------------------------------- trace (text from waves)
def vcd_trace(path, sigs, t0, t1, limit):
    ids, scope, cur, rows = {}, [], 0, []
    want = [s.strip() for s in sigs]
    with open(path, errors='replace') as f:
        in_defs = True
        for line in f:
            tok = line.split()
            if not tok:
                continue
            if in_defs:
                if tok[0] == '$scope':
                    scope.append(tok[2])
                elif tok[0] == '$upscope':
                    scope.pop()
                elif tok[0] == '$var':
                    full = '.'.join(scope + [tok[4]])
                    for w in want:
                        if full == w or full.endswith('.' + w):
                            ids.setdefault(tok[3], []).append(full)
                elif tok[0] == '$enddefinitions':
                    in_defs = False
                    if not ids:
                        print(f'trace: none of {want} found in {path}')
                        return 1
                continue
            c = tok[0][0]
            if c == '#':
                cur = int(tok[0][1:])
                if t1 is not None and cur > t1:
                    break
                continue
            if c in 'bBrR' and len(tok) == 2:
                val, ident = tok[0][1:], tok[1]
            elif c in '01xXzZ':
                val, ident = tok[0][0], tok[0][1:]
            else:
                continue
            if ident in ids and (t0 is None or cur >= t0):
                for name in ids[ident]:
                    v = val
                    if c in 'bB' and set(v) <= set('01'):
                        v = f"{v} (0x{int(v, 2):x})"
                    rows.append(f'{cur:>12}  {name} = {v}')
                if len(rows) >= limit:
                    break
    print('\n'.join(rows[:limit]) or 'trace: no changes in window')
    if len(rows) >= limit:
        print(f'... capped at {limit} changes (use --max / narrower --from/--to)')
    return 0


def do_trace(a):
    sigs = a.signals.split(',')
    if a.file.endswith('.fsdb'):
        cmd = ['fsdbreport', a.file, '-s'] + ['/' + s.replace('.', '/') for s in sigs]
        if a.t_from is not None:
            cmd += ['-bt', str(a.t_from)]
        if a.t_to is not None:
            cmd += ['-et', str(a.t_to)]
        cmd += ['-o', a.file + '.trace.txt']
        rc = sh(cmd, a)
        if rc == 0 and not a.dry_run:
            with open(a.file + '.trace.txt', errors='replace') as f:
                for i, line in enumerate(f):
                    if i >= a.max:
                        print(f'... capped at {a.max} lines; full: {a.file}.trace.txt')
                        break
                    print(line.rstrip())
        return rc
    return vcd_trace(a.file, sigs, a.t_from, a.t_to, a.max)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--sim')
    ap.add_argument('--out')
    ap.add_argument('--dry-run', action='store_true')
    sp = ap.add_subparsers(dest='cmd', required=True)
    c = sp.add_parser('compile')
    c.add_argument('-f', action='append', required=True)
    c.add_argument('--top', required=True)
    c.add_argument('--uvm', action='store_true')
    c.add_argument('--cov', action='store_true')
    c.add_argument('--cov-scope', nargs='*', default=[])
    c.add_argument('--waves', action='store_true')
    c.add_argument('-D', action='append', default=[])
    c.add_argument('--cflags', action='append', default=[])
    for name in ('run', 'waves', 'regress'):
        r = sp.add_parser(name)
        r.add_argument('--reqs')
        r.add_argument('--plusarg', action='append', default=[])
        if name == 'regress':
            r.add_argument('--tests', default='')
            r.add_argument('--seeds', type=int, default=10)
            r.add_argument('--seed-base', type=int, default=1)
            r.add_argument('-j', type=int, default=os.cpu_count() or 2)
            r.add_argument('--rtl', nargs='*', default=[])
            r.add_argument('--min', action='append', default=[])
        else:
            r.add_argument('--test', default='')
            r.add_argument('--seed', type=int, default=1)
            if name == 'run':
                r.add_argument('--waves', action='store_true')
    t = sp.add_parser('trace')
    t.add_argument('--file', required=True)
    t.add_argument('--signals', required=True)
    t.add_argument('--from', dest='t_from', type=int)
    t.add_argument('--to', dest='t_to', type=int)
    t.add_argument('--max', type=int, default=200)
    a = ap.parse_args()
    if a.cmd == 'trace':
        return do_trace(a)
    a.sim = pick_sim(a.sim)
    a.out = a.out or os.path.join('build', a.sim)
    if a.cmd != 'compile' and os.path.exists(state_path(a)):
        a.sim = json.load(open(state_path(a)))['sim']
    return {'compile': do_compile, 'run': do_run, 'waves': do_waves, 'regress': do_regress}[a.cmd](a)


if __name__ == '__main__':
    sys.exit(main())
