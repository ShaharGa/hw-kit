#!/usr/bin/env python3
"""Interface-contract monitor: detect and explain changes to shared packages and top ports.

The contract between RTL and DV is: every package's typedefs (enums, structs,
unions), parameters/localparams, and the top module's ports. This tool
snapshots that contract from the *elaborated* design (resolved widths and
values) and diffs it into readable, field-level change statements, so the
orchestrator can notify the verification side exactly what changed.

usage:
  contract_watch.py snapshot --lock LOCK.json -- <slang args>   (baseline at spec freeze)
  contract_watch.py diff     --lock LOCK.json -- <slang args>   (exit 0 unchanged, 3 changed)
  contract_watch.py accept   --lock LOCK.json -- <slang args>   (diff, then make current the new baseline)
  add --map docs/map.yaml to diff/accept to list the context packets to rebuild
  e.g. contract_watch.py diff --lock docs/contract.lock.json -- -I common -f rtl/blk.f --top blk_top
exit:  0 unchanged / written · 3 contract changed · 2 tool or elaboration failure
"""
import hashlib
import json
import re
import shlex
import sys

import pyslang


def elaborate(slang_args):
    D = pyslang.driver
    d = D.Driver()
    d.addStandardArgs()
    if not d.parseCommandLine(shlex.join(["slang", *slang_args]), D.CommandLineOptions()):
        sys.exit(2)
    if not d.processOptions() or not d.parseAllSources():
        sys.exit(2)
    comp = d.createCompilation()
    errs = [x for x in comp.getAllDiagnostics() if x.isError()]
    if errs:
        print(f"contract_watch: design has {len(errs)} elaboration errors — run slang_check.py first")
        sys.exit(2)
    return comp


def type_text(t):
    s = str(t)
    s = re.sub(r"\}[\w:$]+$", "}", s)          # drop trailing "pkg::name" / anonymous suffix
    return s


def split_members(body):
    """'logic a;logic [3:0] b;' -> {'a': 'logic', 'b': 'logic[3:0]'}"""
    out = {}
    for part in [p.strip() for p in body.split(";") if p.strip()]:
        m = re.match(r"(.*?)\s*(\w+)\s*$", part)
        if m:
            out[m.group(2)] = m.group(1).strip()
    return out


def describe_type(t):
    txt = type_text(t)
    entry = {"text": txt, "bits": getattr(t, "bitWidth", None)}
    m = re.match(r"(struct|union)\s*(packed)?\s*\{(.*)\}$", txt)
    if m:
        entry["kind"] = m.group(1)
        entry["fields"] = split_members(m.group(3))
    m = re.match(r"enum\s*\{(.*)\}$", txt)
    if m:
        entry["kind"] = "enum"
        entry["literals"] = dict(x.split("=", 1) if "=" in x else (x, "") for x in m.group(1).split(","))
    return entry


def snapshot(comp):
    c = {"packages": {}, "top": {}}
    for pkg in comp.getPackages():
        if pkg.name == "std":
            continue
        items = {}
        for m in pkg:
            k = str(m.kind).split(".")[-1]
            if k == "TypeAlias":
                items[m.name] = {"type": describe_type(m.targetType.type)}
            elif k == "Parameter":
                try:
                    items[m.name] = {"param": str(m.value), "local": bool(m.isLocalParam)}
                except Exception:
                    items[m.name] = {"param": "?"}
        c["packages"][pkg.name] = items
    for inst in comp.getRoot().topInstances:
        ports = {}
        for p in inst.body.portList:
            try:
                ports[p.name] = f"{str(p.direction).split('.')[-1].lower()} {type_text(p.type)}"
            except Exception:
                ports[p.name] = str(p.kind)
        params = {}
        for p in inst.body.parameters:
            try:
                params[p.name] = str(p.value)
            except Exception:
                pass
        c["top"][inst.name] = {"ports": ports, "params": params}
    blob = json.dumps(c, sort_keys=True)
    c["hash"] = hashlib.sha256(blob.encode()).hexdigest()[:12]
    return c


def diff(old, new):
    ch = []
    for pkg in sorted(set(old["packages"]) | set(new["packages"])):
        a = old["packages"].get(pkg)
        b = new["packages"].get(pkg)
        if a is None:
            ch.append(f"package `{pkg}` added")
            continue
        if b is None:
            ch.append(f"package `{pkg}` removed")
            continue
        for name in sorted(set(a) | set(b)):
            x, y = a.get(name), b.get(name)
            if x == y:
                continue
            if x is None:
                ch.append(f"{pkg}::{name} added — {y.get('type', {}).get('text') or y.get('param')}")
                continue
            if y is None:
                ch.append(f"{pkg}::{name} removed")
                continue
            if "param" in x or "param" in y:
                ch.append(f"{pkg}::{name} value {x.get('param')} → {y.get('param')}")
                continue
            tx, ty = x["type"], y["type"]
            if tx.get("kind") in ("struct", "union") and ty.get("kind") == tx.get("kind"):
                fx, fy = tx["fields"], ty["fields"]
                for f in fx:
                    if f not in fy:
                        ch.append(f"{pkg}::{name}: field `{f}` removed")
                    elif fx[f] != fy[f]:
                        ch.append(f"{pkg}::{name}: field `{f}` {fx[f]} → {fy[f]}")
                for f in fy:
                    if f not in fx:
                        ch.append(f"{pkg}::{name}: field `{f}` added ({fy[f]})")
                if list(fx) != list(fy) and set(fx) == set(fy):
                    ch.append(f"{pkg}::{name}: field ORDER changed (packed bit positions move)")
            elif tx.get("kind") == "enum" and ty.get("kind") == "enum":
                lx, ly = tx["literals"], ty["literals"]
                for l in lx:
                    if l not in ly:
                        ch.append(f"{pkg}::{name}: literal `{l}` removed")
                    elif lx[l] != ly[l]:
                        ch.append(f"{pkg}::{name}: literal `{l}` value {lx[l]} → {ly[l]}")
                for l in ly:
                    if l not in lx:
                        ch.append(f"{pkg}::{name}: literal `{l}` added ({ly[l]})")
            else:
                ch.append(f"{pkg}::{name} type `{tx['text']}` → `{ty['text']}`")
            if tx.get("bits") != ty.get("bits"):
                ch.append(f"{pkg}::{name}: total width {tx.get('bits')} → {ty.get('bits')} bits")
    for top in sorted(set(old["top"]) | set(new["top"])):
        a = old["top"].get(top, {"ports": {}, "params": {}})
        b = new["top"].get(top, {"ports": {}, "params": {}})
        for p in sorted(set(a["ports"]) | set(b["ports"])):
            x, y = a["ports"].get(p), b["ports"].get(p)
            if x != y:
                ch.append(f"top `{top}` port `{p}`: {x or 'absent'} → {y or 'removed'}")
        for p in sorted(set(a["params"]) | set(b["params"])):
            x, y = a["params"].get(p), b["params"].get(p)
            if x != y:
                ch.append(f"top `{top}` parameter `{p}`: {x or 'absent'} → {y or 'removed'}")
    return ch


def main():
    a = sys.argv[1:]
    if len(a) < 3 or a[0] not in ("snapshot", "diff", "accept") or "--lock" not in a or "--" not in a:
        sys.exit(__doc__)
    cmd = a[0]
    lock = a[a.index("--lock") + 1]
    comp = elaborate(a[a.index("--") + 1:])
    cur = snapshot(comp)
    if cmd == "snapshot":
        json.dump(cur, open(lock, "w"), indent=1, sort_keys=True)
        print(f"contract snapshot {cur['hash']} written to {lock}")
        return
    try:
        old = json.load(open(lock))
    except OSError:
        print(f"no baseline at {lock} — run snapshot first")
        sys.exit(2)
    changes = diff(old, cur)
    if not changes:
        print(f"contract unchanged ({cur['hash']})")
        return
    print(f"CONTRACT CHANGED {old.get('hash')} → {cur['hash']} ({len(changes)} changes):")
    for c in changes:
        print(f"- {c}")
    if "--map" in a[:a.index("--")]:
        names = sorted({n for c in changes for n in re.findall(r"\w+::(\w+)", c)})
        if names:
            import subprocess
            here = __import__("os").path.dirname(__import__("os").path.realpath(__file__))
            r = subprocess.run([sys.executable, "-I", f"{here}/context_pack.py", "affected",
                                "--map", a[a.index("--map") + 1], *names], capture_output=True, text=True)
            print("packets to rebuild:")
            print("\n".join("  " + x for x in r.stdout.strip().splitlines()))
    if cmd == "accept":
        json.dump(cur, open(lock, "w"), indent=1, sort_keys=True)
        print(f"baseline updated to {cur['hash']}")
    sys.exit(3)


if __name__ == "__main__":
    main()
