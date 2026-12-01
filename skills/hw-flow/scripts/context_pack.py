#!/usr/bin/env python3
"""Build a context packet: the minimal, task-specific input for one agent.

Instead of reading whole documents, an agent reads one packet assembled from
the block's routing map (docs/<blk>/map.yaml): its MAS section, the text of its
requirements, only the package types it uses (resolved by slang), neighbours'
ports (never their code), and only the rules for its role.

usage:
  context_pack.py designer   --map docs/map.yaml SUBMODULE
  context_pack.py integrator --map docs/map.yaml
  context_pack.py dv-model   --map docs/map.yaml
  context_pack.py uvm-if     --map docs/map.yaml INTERFACE
  context_pack.py fixer      --map docs/map.yaml --file F --line N --signature "..." [--seed S] [--log L]
  context_pack.py reviewer   --map docs/map.yaml --files F1 F2 ... [--diff PATCH]
  context_pack.py affected   --map docs/map.yaml NAME [NAME ...]   (targets using these types)
options: --out FILE (default docs/packets/<role>-<target>.md) · --budget TOKENS (default 10000)
exit:  0 ok · 4 packet over budget (written anyway) · 2 usage/map error
"""
import os
import re
import shlex
import subprocess
import sys

HERE = os.path.dirname(os.path.realpath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)
KIT = os.path.dirname(os.path.dirname(HERE))           # .../skills
RULES = {
    "coding": f"{KIT}/rtl-design/references/coding-rules.md",
    "declaration": f"{KIT}/rtl-design/references/declaration-rules.md",
    "interface": f"{KIT}/rtl-design/references/interface-rules.md",
    "cdc": f"{KIT}/rtl-design/references/cdc-reset.md",
    "uvm": f"{KIT}/uvm-verification/references/uvm-coding-rules.md",
    "sva": f"{KIT}/uvm-verification/references/coverage-sva.md",
    "review-rtl": f"{KIT}/hw-spec-docs/references/review-rtl.md",
    "review-dv": f"{KIT}/hw-spec-docs/references/review-dv.md",
}
ROLE_RULES = {
    "designer": ["coding", "declaration"],
    "integrator": ["coding", "declaration"],
    "dv-model": [],
    "uvm-if": ["uvm"],
    "fixer": [],
    "reviewer": ["review-rtl"],
}


# ---------------------------------------------------------------- map + docs
def load_map(path):
    try:
        import yaml
    except ImportError:
        sys.exit("context_pack: needs PyYAML (pip install pyyaml)")
    m = yaml.safe_load(open(path))
    m["_dir"] = os.path.dirname(os.path.abspath(path))
    return m


def p(m, rel):
    return os.path.normpath(os.path.join(m["_dir"], rel)) if rel else None


def demote(text, by=2):
    """Push embedded markdown headings down so they nest under the packet's sections."""
    if not text:
        return text
    out, fence = [], False
    for ln in text.splitlines():
        if ln.startswith("```"):
            fence = not fence
        out.append(("#" * by + ln) if (not fence and re.match(r"^#+\s", ln)) else ln)
    return "\n".join(out)


def read(path):
    try:
        return open(path, errors="replace").read()
    except OSError:
        return None


def section(md, title_regex):
    """Markdown section whose heading matches title_regex, up to the next heading of same/higher level."""
    if md is None:
        return None
    lines = md.splitlines()
    for i, ln in enumerate(lines):
        m = re.match(r"^(#+)\s+(.*)", ln)
        if m and re.search(title_regex, m.group(2), re.I):
            lvl = len(m.group(1))
            out = [ln]
            for nxt in lines[i + 1:]:
                h = re.match(r"^(#+)\s", nxt)
                if h and len(h.group(1)) <= lvl:
                    break
                out.append(nxt)
            return "\n".join(out).strip()
    return None


def req_texts(m, ids):
    spec = read(p(m, m.get("spec", "spec.md"))) or ""
    lines = spec.splitlines()
    out = []
    for rid in ids:
        hit = None
        for i, ln in enumerate(lines):
            if re.search(rf"\b{re.escape(rid)}\b", ln):
                chunk = [ln]
                for nxt in lines[i + 1:i + 8]:
                    if not nxt.strip() or "REQ-" in nxt or nxt.startswith("#"):
                        break
                    chunk.append(nxt)
                hit = "\n".join(chunk)[:700]
                break
        out.append(hit or f"{rid}: NOT FOUND in spec — ask the architect")
    return out


# ---------------------------------------------------------------- types (slang)
_pkg_cache = {}


def package_items(m):
    if "items" in _pkg_cache:
        return _pkg_cache["items"]
    import pyslang
    import contract_watch as cw
    args = []
    for d in m.get("include_dirs", []):
        args += ["-I", p(m, d)]
    args += [p(m, f) for f in m.get("package_files", [])]
    D = pyslang.driver
    drv = D.Driver()
    drv.addStandardArgs()
    items = {}
    if drv.parseCommandLine(shlex.join(["slang", "--lint-only", *args]), D.CommandLineOptions()) \
            and drv.processOptions() and drv.parseAllSources():
        comp = drv.createCompilation()
        for pkg in comp.getPackages():
            if pkg.name == "std":
                continue
            for sym in pkg:
                k = str(sym.kind).split(".")[-1]
                if k == "TypeAlias":
                    t = sym.targetType.type
                    items[sym.name] = (f"typedef {cw.type_text(t)} {pkg.name}::{sym.name};"
                                       f"  // {getattr(t, 'bitWidth', '?')} bits")
                elif k == "Parameter":
                    try:
                        items[sym.name] = f"localparam {pkg.name}::{sym.name} = {sym.value};"
                    except Exception:
                        pass
    _pkg_cache["items"] = items
    return items


def types_block(m, names):
    items = package_items(m)
    out = []
    for n in names:
        key = n.split("::")[-1]
        out.append(items.get(key, f"// {n}: NOT FOUND in package_files"))
    return "\n".join(out)


# ---------------------------------------------------------------- ports
def rtl_ports(path, module):
    """ANSI port list of `module` from an RTL file (syntax only, no elaboration)."""
    try:
        import pyslang
        tree = pyslang.syntax.SyntaxTree.fromFile(path)
    except Exception:
        return None
    K = pyslang.syntax.SyntaxKind
    found = []

    def cb(n):
        if getattr(n, "kind", None) == K.ModuleDeclaration and n.header.name.valueText == module:
            ports = getattr(n.header.ports, "ports", None) or []
            for pt in ports:
                if hasattr(pt, "kind") and "Port" in str(pt.kind):
                    found.append(" ".join(str(pt).split()))
    tree.root.visit(cb)
    return "\n".join(found) if found else None


def ports_of(m, name):
    sub = m.get("submodules", {}).get(name, {})
    rtl = sub.get("rtl")
    if rtl:
        got = rtl_ports(os.path.join(p(m, m.get("rtl_dir", "../rtl")), rtl), name)
        if got:
            return f"```systemverilog\n{got}\n```"
    sec = section(read(p(m, sub.get("mas"))), r"\bports?\b|interface")
    return sec or f"(no port list yet for {name} — see its MAS once written)"


def rules_block(names):
    out = []
    for n in names:
        txt = read(RULES.get(n, ""))
        if txt:
            out.append(txt.strip())
    return "\n\n".join(out)


# ---------------------------------------------------------------- roles
def designer(m, target, a):
    sub = m["submodules"].get(target)
    if sub is None:
        sys.exit(f"context_pack: no submodule `{target}` in map")
    parts = [("Task scope", f"Implement submodule `{target}` only. Other submodules are written by "
                            f"other agents; use only their ports below, never their code."),
             ("MAS", read(p(m, sub.get("mas"))) or "(MAS section missing)"),
             ("Requirements", "\n".join(req_texts(m, sub.get("reqs", [])))),
             ("Package types used", f"```systemverilog\n{types_block(m, sub.get('types', []))}\n```")]
    for nb in sub.get("neighbours", []):
        parts.append((f"Neighbour `{nb}` ports", ports_of(m, nb)))
    if sub.get("tests"):
        parts.append(("Tests that will exercise it", ", ".join(sub["tests"])))
    return parts, ROLE_RULES["designer"] + [r for r in sub.get("rules", []) if r not in ("coding", "declaration")]


def integrator(m, target, a):
    parts = [("Task scope", f"Write the top level `{m.get('top')}`: instantiate and connect the submodules, "
                            "own the filelist, run full lint/synth. Do not edit submodule internals."),
             ("Overview", read(p(m, m.get("overview"))) or "(overview missing)"),
             ("Package", f"```systemverilog\n{chr(10).join(package_items(m).values())}\n```")]
    for name in m.get("submodules", {}):
        parts.append((f"`{name}` ports", ports_of(m, name)))
    return parts, ROLE_RULES["integrator"]


def dv_model(m, target, a):
    spec = read(p(m, m.get("spec", "spec.md"))) or ""
    parts = [("Task scope", "Write the reference model from the requirements and behaviour below. "
                            "Never read RTL bodies."),
             ("Requirements", spec),
             ("Overview", read(p(m, m.get("overview"))) or ""),
             ("Package", f"```systemverilog\n{chr(10).join(package_items(m).values())}\n```"),
             ("Top ports", ports_of(m, m.get("top")) if m.get("top") in m.get("submodules", {})
              else section(read(p(m, m.get("overview"))), r"top.*port|exact interface|ports") or "")]
    return parts, ROLE_RULES["dv-model"]


def uvm_if(m, target, a):
    it = m.get("interfaces", {}).get(target)
    if it is None:
        sys.exit(f"context_pack: no interface `{target}` in map")
    parts = [("Task scope", f"Write the UVM agent for interface `{target}` only."),
             ("Protocol", read(p(m, it.get("mas"))) or "(interface section missing)"),
             ("Requirements", "\n".join(req_texts(m, it.get("reqs", [])))),
             ("Types", f"```systemverilog\n{types_block(m, it.get('types', []))}\n```")]
    return parts, ROLE_RULES["uvm-if"]


def file_to_sub(m, path):
    base = os.path.basename(path)
    for name, sub in m.get("submodules", {}).items():
        if sub.get("rtl") == base or base.startswith(name):
            return name, sub
    return None, None


def window(path, line, radius=40):
    src = read(path)
    if src is None:
        return f"(cannot read {path})"
    lines = src.splitlines()
    lo, hi = max(0, line - radius - 1), min(len(lines), line + radius)
    return "```systemverilog\n" + "\n".join(f"{i + 1:5d}  {lines[i]}" for i in range(lo, hi)) + "\n```"


def fixer(m, target, a):
    if not a.get("file") or not a.get("line"):
        sys.exit("context_pack fixer: needs --file and --line")
    f, ln = a["file"], int(a["line"])
    name, sub = file_to_sub(m, f)
    parts = [("Bug", f"signature: {a.get('signature', '?')}\nseed: {a.get('seed', '?')}\nsuspected: {f}:{ln}"),
             ("Code around the suspected line", window(f, ln))]
    if a.get("log"):
        r = subprocess.run([sys.executable, "-I", f"{HERE}/sim_summary.py", "--first", "3", a["log"]],
                           capture_output=True, text=True)
        parts.append(("Log summary", r.stdout.strip()[:3000]))
        lines = (read(a["log"]) or "").splitlines()
        first = next((i for i, x in enumerate(lines) if re.search(r"UVM_(ERROR|FATAL)\s*@|Error|FAIL", x)), None)
        if first is not None:
            parts.append(("Log around the first failure",
                          "```\n" + "\n".join(lines[max(0, first - 15):first + 5])[:3000] + "\n```"))
    if sub:
        parts.append((f"Governing MAS (`{name}`)", read(p(m, sub.get("mas"))) or ""))
        parts.append(("Requirements", "\n".join(req_texts(m, sub.get("reqs", [])))))
    return parts, ROLE_RULES["fixer"]


def reviewer(m, target, a):
    files = a.get("files", [])
    parts = [("Scope", "Review only these changes:\n" + "\n".join(f"- {f}" for f in files))]
    if a.get("diff"):
        parts.append(("Diff", "```diff\n" + (read(a["diff"]) or "")[:20000] + "\n```"))
    seen = set()
    for f in files:
        name, sub = file_to_sub(m, f)
        if sub and name not in seen:
            seen.add(name)
            parts.append((f"MAS for `{name}`", read(p(m, sub.get("mas"))) or ""))
    return parts, ROLE_RULES["reviewer"]


def affected(m, names):
    keys = {n.split("::")[-1] for n in names}
    hits = []
    for kind in ("submodules", "interfaces"):
        for t, d in (m.get(kind) or {}).items():
            used = {x.split("::")[-1] for x in d.get("types", [])}
            if used & keys:
                role = "designer" if kind == "submodules" else "uvm-if"
                hits.append(f"{role} {t}  (uses {', '.join(sorted(used & keys))})")
    print("\n".join(hits) if hits else "no packets use these names")
    print("always rebuild: integrator, dv-model")


# ---------------------------------------------------------------- main
def main():
    a = sys.argv[1:]
    roles = {"designer": designer, "integrator": integrator, "dv-model": dv_model,
             "uvm-if": uvm_if, "fixer": fixer, "reviewer": reviewer}
    if not a or (a[0] not in roles and a[0] != "affected") or "--map" not in a:
        sys.exit(__doc__)
    role = a.pop(0)
    opts, pos = {}, []
    while a:
        x = a.pop(0)
        if x == "--files":
            opts["files"] = []
            while a and not a[0].startswith("--"):
                opts["files"].append(a.pop(0))
        elif x.startswith("--"):
            opts[x[2:]] = a.pop(0)
        else:
            pos.append(x)
    m = load_map(opts["map"])
    if role == "affected":
        affected(m, pos)
        return
    target = pos[0] if pos else ""
    parts, rules = roles[role](m, target, opts)
    tag = target or (os.path.basename(opts.get("file", "")) if role == "fixer" else "all")
    out = opts.get("out") or os.path.join(m["_dir"], "packets", f"{role}-{tag}.md")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    body = [f"# Context packet — {role} {target}".rstrip(),
            f"Block `{m.get('block', '?')}`. This packet is your input. Read other files only if it is "
            "insufficient, and say in your handoff what was missing.", ""]
    for title, text in parts:
        if text:
            body += [f"## {title}", demote(text.strip()), ""]
    if rules:
        body += ["## Rules for this role", demote(rules_block(rules)), ""]
    txt = "\n".join(body)
    open(out, "w").write(txt)
    tokens = len(txt) // 4
    budget = int(opts.get("budget", 10000))
    print(f"{out}  ~{tokens} tokens" + (f"  OVER BUDGET {budget} — split the target" if tokens > budget else ""))
    sys.exit(4 if tokens > budget else 0)


if __name__ == "__main__":
    main()
