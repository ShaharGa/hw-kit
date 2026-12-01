#!/usr/bin/env python3
"""cov_report.py — coverage closure report: spec features vs. code coverage.

Two kinds of coverage, never mixed:
  1. FUNCTIONAL (spec-driven) — was every REQ tested? From the req_cov_pkg result
     files of all seeds (req_cov_*.txt). A REQ is TESTED when at least one of its
     checks ran over the regression with no failure and every coverage item tagged
     to it reached its goal. SVA cover properties (Verilator v_user points) are
     listed here too.
  2. CODE (structural) — which RTL was exercised: line, branch, toggle (from a
     Verilator coverage.dat, restricted to the RTL dirs), condition/expression
     (simulator-reported), FSM state and FSM transition (from fsm_cov). Code
     coverage finds dead or unexercised logic; it never proves a feature works.

Usage:
  cov_report.py --req-cov run*/req_cov_*.txt [--reqs reqs.txt]
                [--vl-cov cov_*.dat --rtl rtl/blk] [--metric condition=812/900 ...]
                [--urg urgReport [--urg-scope tb_top.u_dut]]
                [--min line=95 --min branch=90 ...] [--md OUT.md] [--json OUT.json]
--reqs: the REQ list from `req_trace.py --emit-reqs` (adds REQs no run loaded).
--urg: a Synopsys URG text report dir (urg -dir cov.vdb -format text -report DIR);
       reads dashboard.txt (and hierarchy.txt for --urg-scope). LINE, COND, TOGGLE,
       FSM, BRANCH become code metrics; ASSERT is reported with functional coverage.
--metric: numbers from any other simulator, NAME=COVERED/TOTAL or NAME=PCT;
          NAME is one of line, branch, condition, toggle, fsm_state, fsm_arc.
Exit: 0 closed (every REQ tested or exempt, --min met) · 1 holes · 2 input error.
"""
import argparse
import glob
import json
import os
import re
import sys

EXEMPT = ('INSPECTION', 'BUILD', 'WAIVED')
METRICS = ('line', 'branch', 'condition', 'toggle', 'fsm', 'fsm_state', 'fsm_arc')
URG_COLS = {'LINE': 'line', 'COND': 'condition', 'TOGGLE': 'toggle', 'FSM': 'fsm', 'BRANCH': 'branch', 'ASSERT': 'assert'}


def expand(patterns):
    out = []
    for p in patterns:
        hits = sorted(glob.glob(p))
        out += hits if hits else [p]
    return out


def load_req_cov(files, reqs_file):
    reqs, order, items, runs = {}, [], {}, 0

    def add_req(rid, method):
        if rid not in reqs:
            reqs[rid] = {'method': method, 'checks': 0, 'fails': 0}
            order.append(rid)
        elif reqs[rid]['method'] == 'UNLISTED' and method != 'UNLISTED':
            reqs[rid]['method'] = method

    if reqs_file:
        for line in open(reqs_file):
            f = line.split()
            if len(f) >= 2:
                add_req(f[0], f[1])
    for fn in files:
        if not os.path.exists(fn):
            raise FileNotFoundError(fn)
        runs += 1
        for line in open(fn):
            f = line.split()
            if not f:
                continue
            if f[0] == 'REQ' and len(f) == 5:
                add_req(f[1], f[2])
                reqs[f[1]]['checks'] += int(f[3])
                reqs[f[1]]['fails'] += int(f[4])
            elif f[0] == 'ITEM' and len(f) == 6:
                key = (f[1], f[2])
                it = items.setdefault(key, {'req': f[1], 'name': f[2], 'kind': f[3], 'hits': 0, 'goal': 0})
                goal = int(f[5])
                if goal == 100 and f[3] == 'FUNC':
                    it['hits'] = max(it['hits'], int(f[4]))      # covergroup percentage: best run
                else:
                    it['hits'] += int(f[4])
                it['goal'] = max(it['goal'], goal)
    return reqs, order, items, runs


def req_status(rid, r, items):
    if r['method'] in EXEMPT:
        return r['method']
    mine = [i for i in items.values() if i['req'] == rid and i['kind'] == 'FUNC']
    if r['checks'] == 0:
        return 'UNTESTED'
    if r['fails']:
        return 'FAILING'
    if any(i['hits'] < i['goal'] for i in mine):
        return 'PARTIAL'
    return 'TESTED'


def load_verilator(files, rtl_dirs):
    """Merge Verilator coverage.dat files; return per-type points {key: count}."""
    pts = {'line': {}, 'branch': {}, 'toggle': {}, 'user': {}}
    page_map = {'v_line': 'line', 'v_branch': 'branch', 'v_toggle': 'toggle', 'v_user': 'user'}
    roots = [os.path.realpath(d) for d in rtl_dirs]
    rx = re.compile(r"^C '(.*)' (\d+)\s*$")
    for fn in files:
        if not os.path.exists(fn):
            raise FileNotFoundError(fn)
        for line in open(fn, encoding='latin-1'):
            m = rx.match(line)
            if not m:
                continue
            kv = dict(x.split('\x02', 1) for x in m.group(1).split('\x01') if '\x02' in x)
            kind = page_map.get(kv.get('page', '').split('/')[0])
            if not kind:
                continue
            path = os.path.realpath(kv.get('f', ''))
            if kind != 'user' and roots and not any(path.startswith(r + os.sep) for r in roots):
                continue
            key = (kv.get('f', ''), kv.get('l', ''), kv.get('n', ''), kv.get('o', ''), kv.get('h', ''))
            pts[kind][key] = pts[kind].get(key, 0) + int(m.group(2))
    return pts


def load_urg(report_dir, scope=None):
    """Parse URG text tables: a header row naming SCORE and metric columns, then data
    rows of percentages ('--' = not collected), optionally ending in an instance name."""
    out, total, inst = {}, None, {}
    files = [os.path.join(report_dir, 'dashboard.txt'), os.path.join(report_dir, 'hierarchy.txt')]
    if not os.path.exists(files[0]):
        raise FileNotFoundError(files[0])
    for fn in files:
        if not os.path.exists(fn):
            continue
        cols = None
        for line in open(fn, errors='replace'):
            tok = line.split()
            if tok and tok[0] == 'SCORE' and any(t in URG_COLS for t in tok):
                cols = [t for t in tok if t in ('SCORE', 'NAME') or t in URG_COLS]
                continue
            if not cols or not tok:
                cols = None if not tok else cols
                continue
            vals = [t for t in tok if re.fullmatch(r'\d+(\.\d+)?|--', t)]
            metric_cols = [c for c in cols if c != 'NAME']
            if len(vals) < len(metric_cols) or not re.fullmatch(r'\d+(\.\d+)?|--', tok[0]):
                continue
            row = {URG_COLS[c]: (None if v == '--' else float(v))
                   for c, v in zip(metric_cols, vals) if c in URG_COLS}
            rest = [t for t in tok[len(vals):] if not re.fullmatch(r'\d+(\.\d+)?|--|\(\S*\)', t)]
            if rest:
                inst[rest[-1]] = row
            elif total is None:
                total = row
    row = inst.get(scope) if scope else total
    if row is None:
        raise ValueError(f'URG: no {"instance " + scope if scope else "total"} row in {report_dir}')
    for k, v in row.items():
        if v is not None:
            out[k] = {'pct': v, 'source': f'urg{":" + scope if scope else ""}'}
    return out


def parse_metric(s):
    name, _, val = s.partition('=')
    if name not in METRICS or not val:
        raise ValueError(f'bad --metric {s!r} (NAME=COV/TOT or NAME=PCT, NAME in {", ".join(METRICS)})')
    if '/' in val:
        c, t = val.split('/', 1)
        return name, {'covered': int(c), 'total': int(t), 'source': 'simulator'}
    return name, {'pct': float(val), 'source': 'simulator'}


def pct(m):
    if 'pct' in m:
        return m['pct']
    return 100.0 * m['covered'] / m['total'] if m.get('total') else None


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--req-cov', nargs='+', default=[])
    ap.add_argument('--reqs')
    ap.add_argument('--vl-cov', nargs='*', default=[])
    ap.add_argument('--rtl', nargs='*', default=[])
    ap.add_argument('--metric', action='append', default=[])
    ap.add_argument('--urg')
    ap.add_argument('--urg-scope')
    ap.add_argument('--min', action='append', default=[])
    ap.add_argument('--max', type=int, default=25)
    ap.add_argument('--md')
    ap.add_argument('--json')
    a = ap.parse_args()
    if not a.req_cov and not a.reqs:
        print('cov_report: need --req-cov files (and/or --reqs)', file=sys.stderr)
        return 2
    try:
        reqs, order, items, runs = load_req_cov(expand(a.req_cov), a.reqs)
        vl = load_verilator(expand(a.vl_cov), a.rtl) if a.vl_cov else None
        metrics = load_urg(a.urg, a.urg_scope) if a.urg else {}
        metrics.update(dict(parse_metric(m) for m in a.metric))
        mins = {k: float(v) for k, _, v in (m.partition('=') for m in a.min)}
    except (OSError, ValueError) as e:
        print(f'cov_report: {e}', file=sys.stderr)
        return 2

    # ---- functional
    status = {rid: req_status(rid, reqs[rid], items) for rid in order}
    count = {}
    for s in status.values():
        count[s] = count.get(s, 0) + 1
    scored = [r for r in order if status[r] not in EXEMPT]
    tested = sum(status[r] == 'TESTED' for r in scored)
    sva = None
    if 'assert' in metrics:
        sva = {'pct': metrics.pop('assert')['pct'], 'total': 1, 'covered': None, 'holes': []}
    if vl is not None:
        u = vl['user']
        sva = {'covered': sum(1 for v in u.values() if v), 'total': len(u),
               'holes': [k[3] or f'{os.path.basename(k[0])}:{k[1]}' for k, v in u.items() if not v]}

    # ---- code
    if vl is not None:
        for kind in ('line', 'branch', 'toggle'):
            if kind not in metrics:
                p = vl[kind]
                metrics[kind] = {'covered': sum(1 for v in p.values() if v), 'total': len(p), 'source': 'verilator',
                                 'holes': [f'{os.path.relpath(k[0])}:{k[1]} {k[3]}' for k, v in p.items() if not v]}
    fsm_items = [i for i in items.values() if i['kind'] in ('FSM_STATE', 'FSM_ARC')]
    undeclared = [f"{i['req'][4:]} {i['name'][2:]}" for i in fsm_items if i['kind'] == 'FSM_ARC' and i['goal'] == 0]
    for kind, mname in (('FSM_STATE', 'fsm_state'), ('FSM_ARC', 'fsm_arc')):
        decl = [i for i in fsm_items if i['kind'] == kind and i['goal'] > 0]
        if decl and mname not in metrics:
            metrics[mname] = {'covered': sum(1 for i in decl if i['hits'] >= i['goal']), 'total': len(decl),
                              'source': 'fsm_cov',
                              'holes': [f"{i['req'][4:]} {i['name'][2:]}" for i in decl if i['hits'] < i['goal']]}
    below = [(k, pct(metrics[k]), v) for k, v in mins.items()
             if k in metrics and pct(metrics[k]) is not None and pct(metrics[k]) < v]
    missing_min = [k for k in mins if k not in metrics]

    # ---- report
    L = [f'# Coverage closure — {runs} run(s)', '',
         '## 1. Functional coverage — spec features (closure: every REQ tested)', '',
         f'**{tested}/{len(scored)} REQs tested** · ' +
         ' · '.join(f'{k} {v}' for k, v in sorted(count.items())), '',
         '| REQ | method | checks run | fails | items hit/total | status |', '|---|---|---|---|---|---|']
    for rid in order:
        r = reqs[rid]
        mine = [i for i in items.values() if i['req'] == rid and i['kind'] == 'FUNC']
        ih = f"{sum(i['hits'] >= i['goal'] for i in mine)}/{len(mine)}" if mine else '–'
        L.append(f"| {rid} | {r['method']} | {r['checks']} | {r['fails']} | {ih} | {status[rid]} |")
    holes = [(rid, i['name'], i['hits'], i['goal']) for rid in order for i in items.values()
             if i['req'] == rid and i['kind'] == 'FUNC' and i['hits'] < i['goal']]
    if holes:
        L += ['', 'Functional holes (item: hits/goal):']
        L += [f'- {rid} `{n}`: {h}/{g}' for rid, n, h, g in holes[:a.max]]
    if sva and 'pct' in sva:
        L += ['', f"SVA assertion coverage (URG ASSERT): {sva['pct']:.1f}%"]
    elif sva and sva['total']:
        L += ['', f"SVA cover properties: {sva['covered']}/{sva['total']} hit"]
        L += [f'- never hit: `{h}`' for h in sva['holes'][:a.max]]
    L += ['', '## 2. Code coverage — structural (finds unexercised RTL; does not prove features)', '',
          '| metric | covered | total | % | min | source |', '|---|---|---|---|---|---|']
    for k in METRICS:
        m = metrics.get(k)
        if not m:
            note = ('not available in Verilator; use VCS (-cm cond) or --metric' if k == 'condition' else
                    'URG combined FSM score (VCS)' if k == 'fsm' else 'not measured')
            if k == 'fsm' and ('fsm_state' in metrics or 'fsm_arc' in metrics):
                continue
            if k in ('fsm_state', 'fsm_arc') and 'fsm' in metrics:
                continue
            L.append(f'| {k} | – | – | – | {mins.get(k, "")} | {note} |')
            continue
        p = pct(m)
        L.append(f"| {k} | {m.get('covered', '–')} | {m.get('total', '–')} | "
                 f"{'–' if p is None else f'{p:.1f}'} | {mins.get(k, '')} | {m['source']} |")
    for k in METRICS:
        hs = metrics.get(k, {}).get('holes')
        if hs:
            L += ['', f'{k} holes (first {min(len(hs), a.max)} of {len(hs)}):']
            L += [f'- {h}' for h in hs[:a.max]]
    if undeclared:
        L += ['', 'FSM arcs taken but not in the MAS table (fix the MAS or the RTL):']
        L += [f'- {u}' for u in undeclared[:a.max]]
    closed = tested == len(scored) and not below and not missing_min
    L += ['', '## Verdict', '',
          ('CLOSED' if closed else 'OPEN') +
          f' — functional {tested}/{len(scored)} REQs tested' +
          (f"; code below minimum: {', '.join(f'{k} {p:.1f}<{v}' for k, p, v in below)}" if below else '') +
          (f"; no data for --min {', '.join(missing_min)}" if missing_min else '')]
    text = '\n'.join(L) + '\n'
    if a.md:
        open(a.md, 'w').write(text)
    if a.json:
        json.dump({'runs': runs, 'functional': {'tested': tested, 'scored': len(scored), 'status': status,
                                                'holes': holes, 'sva_cover': sva},
                   'code': metrics, 'fsm_undeclared_arcs': undeclared, 'closed': closed},
                  open(a.json, 'w'), indent=1, default=list)
    # compact stdout: summary + open REQs only
    print(f"cov_report: {runs} run(s) · functional {tested}/{len(scored)} REQs tested · " +
          ' · '.join(f'{k} {v}' for k, v in sorted(count.items())))
    print('code: ' + ' · '.join(f"{k} {pct(metrics[k]):.1f}%" for k in METRICS
                                 if k in metrics and pct(metrics[k]) is not None))
    for rid in [r for r in order if status[r] in ('UNTESTED', 'FAILING', 'PARTIAL')][:a.max]:
        print(f'{status[rid]:<9} {rid}')
    if undeclared:
        print(f'FSM undeclared arcs: {", ".join(undeclared[:6])}')
    print('CLOSED' if closed else 'OPEN')
    return 0 if closed else 1


if __name__ == '__main__':
    sys.exit(main())
