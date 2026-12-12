import json, hashlib, tarfile, sys, os
from pathlib import Path, PurePosixPath
from huggingface_hub import hf_hub_download
root = Path(sys.argv[1]).resolve(); groups = sys.argv[2].split(',')
lock = json.load(open(root / 'benchmark' / 'dataset-lock.json'))
for s in lock['shards']:
    if s['path'].split('/')[1] not in groups: continue
    a = Path(hf_hub_download(lock['repo_id'], s['path'], repo_type='dataset'))
    h = hashlib.sha256(open(a, 'rb').read()).hexdigest()
    assert h == s['sha256'], f'hash mismatch {s["path"]}'
    n = 0
    with tarfile.open(a, 'r:gz') as t:
        for m in t:
            p = PurePosixPath(m.name)
            assert m.isfile() and not p.is_absolute() and '..' not in p.parts, m.name
            dst = root / p; dst.parent.mkdir(parents=True, exist_ok=True)
            if not dst.exists():
                with t.extractfile(m) as src, open(dst, 'wb') as o: o.write(src.read())
            n += 1
    os.remove(os.path.realpath(a))
    print(s['path'].split('/')[1], n, 'files', flush=True)
