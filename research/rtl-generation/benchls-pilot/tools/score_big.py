import json, subprocess, sys, os, collections
from concurrent.futures import ThreadPoolExecutor
root = sys.argv[1]; arms = sys.argv[2:]
S = os.environ.get('EQUIV_CHECK', os.path.expanduser('~/.claude/skills/hw-flow/scripts/equiv_check.py'))
man = json.load(open(f'{root}/manifest.json'))
def run(job):
    m, a = job
    d = f"{root}/orig/{m['id']}"; gate = f"{root}/regen/{a}/{m['id']}.v"
    if not os.path.exists(gate): return (m['id'], a, 'MISSING')
    ex = ['--extra', d + '/lib.v'] if 'lib.v' in m['files'] else []
    r = subprocess.run(['python3', S, '--top', m['top'], '--gold', f"{d}/{m['main']}", '--gate', gate, '--timeout', '180'] + ex,
                       capture_output=True, text=True)
    return (m['id'], a, (r.stdout.split() or ['ERROR'])[0].rstrip(':'))
jobs = [(m, a) for m in man for a in arms]
with ThreadPoolExecutor(8) as ex: res = list(ex.map(run, jobs))
out = {f'{i}|{a}': v for i, a, v in res}
json.dump(out, open(f'{root}/scores_{"".join(arms)}.json', 'w'), indent=1)
ok = lambda v: v.startswith(('EQUIVALENT', 'BOUNDED'))
band = lambda m: '200+' if m['loc'] >= 200 else '100-199' if m['loc'] >= 100 else '50-99'
for a in arms:
    vs = [out[f"{m['id']}|{a}"] for m in man]
    print(f"arm {a}: pass {sum(map(ok, vs))}/{len(man)}  ", dict(collections.Counter(v.split('(')[0] for v in vs)))
    for key, f in (('size', band), ('type', lambda m: m['type'][:4]), ('src', lambda m: m['src'])):
        g = collections.defaultdict(lambda: [0, 0])
        for m in man:
            g[f(m)][1] += 1; g[f(m)][0] += ok(out[f"{m['id']}|{a}"])
        print('   ', key, {k: f'{v[0]}/{v[1]}' for k, v in sorted(g.items())})
