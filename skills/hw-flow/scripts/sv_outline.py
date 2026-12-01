#!/usr/bin/env python3
"""Print the elaborated hierarchy of a SystemVerilog design, compactly.

Gives an agent the structure (instances, parameters, ports) without reading
source files. Uses pyslang.

usage: sv_outline.py [--depth N] [--ports] [--no-params] -- <slang args>
  e.g. sv_outline.py --depth 3 --ports -- -f rtl.f --top soc_top
"""
import shlex, sys
import pyslang

def main():
    a = sys.argv[1:]
    depth, ports, params = 99, False, True
    while a and a[0] != "--":
        o = a.pop(0)
        if o == "--depth": depth = int(a.pop(0))
        elif o == "--ports": ports = True
        elif o == "--no-params": params = False
        else: sys.exit(__doc__)
    if not a: sys.exit(__doc__)
    D = pyslang.driver
    d = D.Driver(); d.addStandardArgs()
    if not d.parseCommandLine(shlex.join(["slang", *a[1:]]), D.CommandLineOptions()):
        sys.exit(2)
    if not d.processOptions() or not d.parseAllSources():
        sys.exit(2)
    comp = d.createCompilation()
    root = comp.getRoot()
    nerr = sum(1 for x in comp.getAllDiagnostics() if x.isError())
    if nerr:
        print(f"warning: {nerr} elaboration errors — outline may be incomplete; run slang_check.py")
    for top in root.topInstances:
        walk(top, 0, depth, ports, params)

def kind_name(sym):
    return str(sym.kind).split(".")[-1]

def walk(inst, lvl, depth, ports, params, label=None):
    body = inst.body
    ind = "  " * lvl
    pstr = ""
    if params:
        ps = []
        for p in body.parameters:
            try:
                v = p.value if hasattr(p, "value") else None
                ps.append(f"{p.name}={v}" if v is not None else p.name)
            except Exception:
                ps.append(p.name)
        pstr = f" #({', '.join(ps)})" if ps else ""
    tag = " [if]" if inst.isInterface else ""
    print(f"{ind}{label or inst.name}: {body.definition.name}{pstr}{tag}")
    if ports:
        for p in body.portList:
            try:
                dirn = str(p.direction).split(".")[-1].lower()
                print(f"{ind}    {dirn:6} {p.type} {p.name}")
            except Exception:
                print(f"{ind}    {kind_name(p).lower():6} {p.name}")
    if lvl + 1 >= depth:
        return
    kids = []
    def cb(s):
        k = kind_name(s)
        if k in ("Instance", "InstanceArray"):
            if s is not inst and s is not body:
                kids.append(s)
                return pyslang.ast.VisitAction.Skip   # don't descend into child bodies here
        return pyslang.ast.VisitAction.Advance
    body.visit(cb)
    base = inst.hierarchicalPath + "."
    for k in kids:
        rel = k.hierarchicalPath[len(base):] if k.hierarchicalPath.startswith(base) else k.name
        if kind_name(k) == "InstanceArray":
            elems = list(k.elements)
            if elems:   # show one representative element
                walk(elems[0], lvl + 1, depth, ports, params,
                     label=f"{rel} x{len(elems)} (e.g. {elems[0].hierarchicalPath[len(base):]})")
        else:
            walk(k, lvl + 1, depth, ports, params, label=rel)

if __name__ == "__main__":
    main()
