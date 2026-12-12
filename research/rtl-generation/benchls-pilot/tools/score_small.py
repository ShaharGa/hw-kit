import json, subprocess, sys, os
root = sys.argv[1]; arms = sys.argv[2:]
S = os.environ.get('EQUIV_CHECK', os.path.expanduser('~/.claude/skills/hw-flow/scripts/equiv_check.py'))
man = json.load(open(os.path.join(root, 'manifest.json')))
res = {}
for m in man:
    d = os.path.join(root, 'orig', m['id']); gold = os.path.join(d, m['main'])
    ex = ['--extra', os.path.join(d, 'lib.v')] if 'lib.v' in m['files'] else []
    row = [m['id'][:34], m['type'][:4], m['src']]
    for a in arms:
        gate = os.path.join(root, 'regen', a, m['id'] + '.v')
        if not os.path.exists(gate):
            v = 'MISSING'
        else:
            r = subprocess.run(['python3', S, '--top', m['top'], '--gold', gold, '--gate', gate, '--timeout', '180'] + ex,
                               capture_output=True, text=True)
            v = r.stdout.split()[0] if r.stdout else 'ERROR'
            if v == 'NOT_EQUIVALENT': v = 'NOT_EQ@' + r.stdout.split('cycle ')[1].split()[0] if 'cycle ' in r.stdout else v
            if v.startswith('ERROR'): v = 'ERROR: ' + r.stdout[7:70].strip()
        res.setdefault(a, []).append(v); row.append(v)
    print(' | '.join(row), flush=True)
for a in arms:
    ok = sum(1 for v in res[a] if v.startswith(('EQUIVALENT', 'BOUNDED')))
    print(f'arm {a}: {ok}/{len(man)} pass (EQUIVALENT or BOUNDED)')
