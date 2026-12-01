#!/usr/bin/env python3
"""req_trace.py — every requirement must reach a check.

Reads the REQ table of a spec and proves, from the sources, that each REQ has:
  - a row in the vplan matrix with a non-empty Check column       (NO_VPLAN)
  - a check in the testbench or RTL that names it                  (NO_CHECK)
  - an RTL assertion, when the spec's verification method says
    SVA / assertion / formal                                       (NO_RTL_SVA)
  - a coverage item that names it, with --require-cover            (NO_COVER)
REQs verified only by inspection or by the build (compile, lint, contract_watch), and REQs waived (vplan "Waivers" section, or a
`req-waive: REQ-...` comment in a source), are exempt.

A generic checker (scoreboard compare against a reference model) covers many REQs:
list them in a comment line right above the compare, e.g. `// checks: REQ-020..025`.

A reference counts when the REQ ID is on the same line as the check (in the
error message, assertion, or covergroup) or in a comment-only line directly
above it (up to 3 lines). Lists and ranges work: "REQ-030/031", "REQ-045, 070",
"REQ-030..032". A short ID (REQ-030) matches the spec's REQ-<BLK>-030 when the
number is unique in the spec.

Usage:
  req_trace.py --spec docs/blk/spec.md [--vplan docs/blk/vplan.md]
               [--rtl rtl/blk ...] [--tb tb/blk ...] [--require-cover]
               [--max N] [--json OUT] [--emit-reqs reqs.txt]
--emit-reqs writes "REQ-ID METHOD" per line (METHOD: SIM, SVA, FORMAL, INSPECTION,
BUILD, WAIVED) for req_cov_pkg's load_reqs() and cov_report.py --reqs.
Exit: 0 every REQ traced · 1 gaps · 2 usage/input error.
"""
import argparse
import json
import os
import re
import sys

SRC_EXT = ('.sv', '.svh', '.v', '.vh', '.py', '.c', '.cc', '.cpp', '.h')
ID_RE = re.compile(r'REQ-(?:([A-Za-z][A-Za-z0-9_]*)-)?(\d+)(?![A-Za-z0-9_])')
CONT_RE = re.compile(r'\s*(/|,|&|\.\.|–|—|\bto\b|\band\b)\s*(?:REQ-(?:([A-Za-z][A-Za-z0-9_]*)-)?)?(\d+)(?![A-Za-z0-9_])')
ASSERT_RE = re.compile(r'`(ASSERT\w*|ASSUME\w*)\b|\bassert\s*(property|final|#0|\()|\bassume\s+property')
COVER_RE = re.compile(r'`COVER\w*\b|\bcover\s*(property|\()|\bcovergroup\b|\bcoverpoint\b|\bbins\b|\bcross\b')
CHECK_RE = re.compile(r'`uvm_(error|fatal)\b|\$(error|fatal)\b|\b\w*_err(or)?\s*\(|REF_ERROR|'
                      r'\bmismatch|\bcompare\w*\s*\(|!==|\bcheck\w*\s*\(|\bassert\b|\braise\b')
INSPECT_RE = re.compile(r'inspect|review|by construction|documentation|n/?a', re.I)
DYNAMIC_RE = re.compile(r'sim|sva|assert|formal|check|test|elaborat|cover|scoreboard|protocol', re.I)
BUILD_RE = re.compile(r'compile|lint|build|contract|outline', re.I)
SVA_RE = re.compile(r'\bSVA\b|assert|formal', re.I)
COMMENT_ONLY_RE = re.compile(r'^\s*(//|#|\*|/\*)')


def expand_ids(text):
    """Yield (prefix|None, number, in_range) for every REQ reference in text, with lists and ranges.
    Numbers strictly inside a range may be absent from the spec; callers skip those silently."""
    for m in ID_RE.finditer(text):
        prefix = m.group(1).upper() if m.group(1) else None
        last = int(m.group(2))
        yield prefix, last, False
        pos = m.end()
        while True:
            c = CONT_RE.match(text, pos)
            if not c:
                break
            sep, p2, num = c.group(1), c.group(2), int(c.group(3))
            p = p2.upper() if p2 else prefix
            if sep in ('..', '–', '—', 'to') and num > last and num - last <= 64:
                for n in range(last + 1, num):
                    yield p, n, True
            yield p, num, False
            last = num
            pos = c.end()


class Spec:
    def __init__(self, path):
        self.reqs = {}      # full id -> {'text', 'method'}
        self.by_num = {}    # number -> [full ids]
        with open(path, encoding='utf-8', errors='replace') as f:
            for line in f:
                s = line.strip()
                if not s.startswith('|'):
                    continue
                cells = [c.strip() for c in s.strip('|').split('|')]
                m = ID_RE.fullmatch(cells[0].strip('*` ')) if cells else None
                if not m or not m.group(1):
                    continue
                rid = f'REQ-{m.group(1).upper()}-{m.group(2)}'
                text = cells[1] if len(cells) > 1 else ''
                method = cells[-1] if len(cells) > 2 else ''
                self.reqs[rid] = {'text': text, 'method': method}
                self.by_num.setdefault(int(m.group(2)), []).append(rid)

    def resolve(self, prefix, num):
        if prefix:
            for rid in self.by_num.get(num, []):
                if rid.split('-')[1] == prefix:
                    return rid
            return None
        ids = self.by_num.get(num, [])
        return ids[0] if len(ids) == 1 else None


def scan_sources(paths, spec, tag, refs, waived, stale):
    for root in paths:
        files = [root] if os.path.isfile(root) else [
            os.path.join(d, n) for d, _, ns in os.walk(root)
            if not any(p.startswith(('obj', '.')) for p in os.path.relpath(d, root).split(os.sep) if p != '.')
            for n in ns]
        for fn in files:
            if not fn.endswith(SRC_EXT):
                continue
            try:
                lines = open(fn, encoding='utf-8', errors='replace').read().splitlines()
            except OSError:
                continue
            for i, line in enumerate(lines):
                if 'REQ-' not in line:
                    continue
                ids = []
                for p, n, in_range in expand_ids(line):
                    rid = spec.resolve(p, n)
                    if rid:
                        ids.append(rid)
                    elif not in_range:
                        stale.add(f'REQ-{p}-{n}' if p else f'REQ-{n:03d}')
                if not ids:
                    continue
                if 'req-waive:' in line:
                    waived.update(ids)
                    continue
                window = [line]
                if COMMENT_ONLY_RE.match(line):
                    window += lines[i + 1:i + 4]
                win = '\n'.join(window)
                kinds = set()
                if ASSERT_RE.search(win):
                    kinds.add('assert')
                if COVER_RE.search(win):
                    kinds.add('cover')
                if CHECK_RE.search(win):
                    kinds.add('check')
                where = f'{os.path.relpath(fn)}:{i + 1}'
                for rid in ids:
                    r = refs.setdefault(rid, {})
                    for k in kinds:
                        r.setdefault(f'{tag}:{k}', where)
                    r.setdefault('any', where)


def scan_vplan(path, spec):
    mapped, with_check, waived = set(), set(), set()
    req_col = chk_col = None
    in_waiver = False
    with open(path, encoding='utf-8', errors='replace') as f:
        for line in f:
            s = line.strip()
            if s.startswith('#'):
                in_waiver = 'waiver' in s.lower() or 'exclusion' in s.lower()
                req_col = chk_col = None
                continue
            if in_waiver:
                for p, n, _ in expand_ids(s):
                    rid = spec.resolve(p, n)
                    if rid:
                        waived.add(rid)
                continue
            if not s.startswith('|'):
                req_col = chk_col = None
                continue
            cells = [c.strip() for c in s.strip('|').split('|')]
            low = [c.lower() for c in cells]
            if any(c.startswith('req') for c in low) and req_col is None:
                req_col = next(i for i, c in enumerate(low) if c.startswith('req'))
                chk_col = next((i for i, c in enumerate(low) if c.startswith('check')), None)
                continue
            if req_col is None or req_col >= len(cells) or set(cells[0]) <= set('-: '):
                continue
            cell = cells[req_col]
            found = list(expand_ids(cell)) or [(None, int(x), False) for x in re.findall(r'\b\d+\b', cell)]
            for p, n, _ in found:
                rid = spec.resolve(p, n)
                if not rid:
                    continue
                mapped.add(rid)
                if chk_col is not None and chk_col < len(cells) and cells[chk_col].strip('-—– '):
                    with_check.add(rid)
    return mapped, with_check, waived


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--spec', required=True)
    ap.add_argument('--vplan')
    ap.add_argument('--rtl', nargs='*', default=[])
    ap.add_argument('--tb', nargs='*', default=[])
    ap.add_argument('--require-cover', action='store_true')
    ap.add_argument('--max', type=int, default=40)
    ap.add_argument('--json')
    ap.add_argument('--emit-reqs')
    a = ap.parse_args()
    for p in [a.spec, a.vplan, *a.rtl, *a.tb]:
        if p and not os.path.exists(p):
            print(f'req_trace: not found: {p}', file=sys.stderr)
            return 2
    spec = Spec(a.spec)
    if not spec.reqs:
        print(f'req_trace: no "| REQ-<BLK>-NNN | ... |" rows in {a.spec}', file=sys.stderr)
        return 2
    refs, waived, stale = {}, set(), set()
    scan_sources(a.rtl, spec, 'rtl', refs, waived, stale)
    scan_sources(a.tb, spec, 'tb', refs, waived, stale)
    mapped = with_check = set()
    if a.vplan:
        mapped, with_check, vw = scan_vplan(a.vplan, spec)
        waived |= vw

    gaps, n_insp, n_checked, n_cov = [], 0, 0, 0
    emit = []
    for rid, info in spec.reqs.items():
        r = refs.get(rid, {})
        method = info['method']
        static = not DYNAMIC_RE.search(method)
        inspection = static and bool(INSPECT_RE.search(method) or BUILD_RE.search(method))
        has_check = any(k.endswith((':check', ':assert')) for k in r)
        has_cover = any(k.endswith(':cover') for k in r)
        n_checked += has_check
        n_cov += has_cover
        cls = ('WAIVED' if rid in waived else
               ('BUILD' if BUILD_RE.search(method) and not INSPECT_RE.search(method) else 'INSPECTION') if inspection else
               'FORMAL' if re.search(r'formal', method, re.I) and not re.search(r'sim', method, re.I) else
               'SVA' if SVA_RE.search(method) else 'SIM')
        emit.append(f'{rid} {cls}')
        if rid in waived:
            continue
        if inspection:
            n_insp += 1
            continue
        why = []
        if a.vplan and rid not in mapped:
            why.append('NO_VPLAN')
        elif a.vplan and rid not in with_check:
            why.append('NO_VPLAN_CHECK')
        if not has_check:
            why.append('NO_CHECK')
        if SVA_RE.search(method) and 'rtl:assert' not in r:
            why.append('NO_RTL_SVA')
        if a.require_cover and not has_cover:
            why.append('NO_COVER')
        if why:
            gaps.append((rid, why, r.get('any', ''), info['text']))

    total = len(spec.reqs)
    print(f'req_trace: {total} REQs · checked {n_checked} · covered {n_cov} · inspection/build {n_insp} '
          f'· waived {len(waived)} · GAPS {len(gaps)}')
    for rid, why, where, text in gaps[:a.max]:
        t = re.sub(r'\s+', ' ', text)[:90]
        hint = f' (mentioned at {where}, not in a check)' if where else ''
        print(f'GAP {rid:<20} {",".join(why):<24} {t}{hint}')
    if len(gaps) > a.max:
        print(f'... {len(gaps) - a.max} more (use --max or --json)')
    if stale:
        print(f'WARN unknown REQ IDs referenced (not in spec): {", ".join(sorted(stale)[:12])}'
              + (' ...' if len(stale) > 12 else ''))
    if a.emit_reqs:
        with open(a.emit_reqs, 'w') as f:
            f.write('\n'.join(emit) + '\n')
    if a.json:
        with open(a.json, 'w') as f:
            json.dump({'total': total, 'checked': n_checked, 'covered': n_cov, 'inspection': n_insp,
                       'waived': sorted(waived), 'stale': sorted(stale),
                       'gaps': [{'id': g[0], 'why': g[1], 'where': g[2], 'text': g[3]} for g in gaps]},
                      f, indent=1)
    return 1 if gaps else 0


if __name__ == '__main__':
    sys.exit(main())
