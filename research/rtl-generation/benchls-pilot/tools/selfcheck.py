import json, subprocess, sys, os
from concurrent.futures import ThreadPoolExecutor
root=sys.argv[1]; S=os.environ.get('EQUIV_CHECK', os.path.expanduser('~/.claude/skills/hw-flow/scripts/equiv_check.py'))
man=json.load(open(f'{root}/manifest_all.json'))
def run(m):
    d=f"{root}/orig/{m['id']}"; ex=['--extra',d+'/lib.v'] if 'lib.v' in m['files'] else []
    r=subprocess.run(['python3',S,'--top',m['top'],'--gold',f"{d}/{m['main']}",'--gate',f"{d}/{m['main']}",'--timeout','150']+ex,capture_output=True,text=True)
    return m['id'], (r.stdout.split() or ['ERROR'])[0]
with ThreadPoolExecutor(8) as ex: res=dict(ex.map(run,man))
json.dump(res,open(f'{root}/selfcheck.json','w'),indent=1)
import collections; print(collections.Counter(res.values()))
