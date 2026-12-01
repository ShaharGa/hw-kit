#!/usr/bin/env python3
"""hw-tools MCP server — FALLBACK for SystemVerilog code navigation.

Agents navigate with the LSP tool (slang-server) first. This server is used
only when the LSP fails: no LSP tool (cloud sessions do not start plugin
language servers), an LSP error/timeout, or a question the LSP cannot answer
(drivers-only, hierarchy with resolved parameters). It keeps each elaborated
design in memory (keyed by filelist + top + file mtimes) and caps every result.

Tools: find_symbol (definition, type, drivers, reads, instances), outline
(hierarchy with resolved parameters). Lint/style/sim summaries are scripts.
Run: python3 hw_tools.py   (stdio transport; needs `pip install mcp pyslang`, mcp 1.x or 2.x)
"""
import contextlib
import io
import os
import shlex
import sys

import pyslang
try:                                    # mcp >= 2.0
    from mcp.server.mcpserver import MCPServer as _Server
except ImportError:                     # mcp 1.x
    from mcp.server.fastmcp import FastMCP as _Server

HERE = os.path.dirname(os.path.realpath(__file__))
SCRIPTS = os.path.join(os.path.dirname(HERE), "scripts")
sys.dont_write_bytecode = True        # keep the config repo clean
sys.path.insert(0, SCRIPTS)
import sv_outline  # noqa: E402  (reuses the outline walker)

MAX_OUT = 6000          # characters returned per call — the context budget
mcp = _Server("hw-tools")
_cache = {}             # (filelist, top, extra) -> (stamp, driver, compilation)


def _cap(s):
    s = s.strip()
    return s if len(s) <= MAX_OUT else s[:MAX_OUT] + f"\n... [{len(s) - MAX_OUT} chars truncated]"



def _slang_args(filelist, top, include_dirs, defines):
    a = []
    for d in include_dirs.split(","):
        if d.strip():
            a += ["-I", d.strip()]
    for d in defines.split(","):
        if d.strip():
            a += ["-D", d.strip()]
    if filelist:
        a += ["-f", filelist]
    if top:
        a += ["--top", top]
    return a


def _stamp(driver):
    files = set()
    for t in driver.syntaxTrees:
        try:
            files.add(t.sourceManager.getFileName(t.root.sourceRange.start))
        except Exception:
            pass
    return tuple(sorted((f, os.path.getmtime(f)) for f in files if os.path.exists(f)))


def _compile(filelist, top, include_dirs, defines):
    """Elaborate once; reuse while no source file changed."""
    key = (os.path.abspath(filelist), top, include_dirs, defines)
    D = pyslang.driver
    d = D.Driver()
    d.addStandardArgs()
    if not d.parseCommandLine(shlex.join(["slang", *_slang_args(filelist, top, include_dirs, defines)]),
                              D.CommandLineOptions()):
        raise ValueError("bad slang arguments")
    if not d.processOptions() or not d.parseAllSources():
        raise ValueError("could not load sources (check filelist / include dirs)")
    stamp = _stamp(d)
    hit = _cache.get(key)
    if hit and hit[0] == stamp:
        return hit[2], True
    comp = d.createCompilation()
    comp.getRoot()
    _cache[key] = (stamp, d, comp)
    return comp, False




@mcp.tool()
def outline(filelist: str, top: str, include_dirs: str = "", defines: str = "",
            depth: int = 3, ports: bool = False) -> str:
    """LSP fallback: elaborated hierarchy with resolved params and ports (cached)."""
    comp, cached = _compile(filelist, top, include_dirs, defines)
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        for inst in comp.getRoot().topInstances:
            sv_outline.walk(inst, 0, depth, ports, True)
    return _cap(("[cached] " if cached else "") + buf.getvalue())


@mcp.tool()
def find_symbol(filelist: str, top: str, name: str, include_dirs: str = "", defines: str = "") -> str:
    """LSP fallback: definition+type, drivers, reads, instances of a name (file:line)."""
    comp, cached = _compile(filelist, top, include_dirs, defines)
    K = pyslang.syntax.SyntaxKind
    decl, assign, inst, uses = [], [], [], []
    for tree in comp.getSyntaxTrees():
        sm = tree.sourceManager

        def where(n):
            loc = n.sourceRange.start
            return f"{os.path.basename(sm.getFileName(loc))}:{sm.getLineNumber(loc)}"

        def cb(n):
            k = getattr(n, "kind", None)
            if k == K.Declarator and n.name.valueText == name:
                typ = str(getattr(n.parent, "type", "") or "").strip() if n.parent is not None else ""
                decl.append(where(n) + (f" `{typ} {name}`" if typ else ""))
            elif k in (K.ModuleDeclaration, K.InterfaceDeclaration, K.PackageDeclaration) \
                    and n.header.name.valueText == name:
                decl.append(where(n) + " (definition)")
            elif k == K.TypedefDeclaration and n.name.valueText == name:
                decl.append(where(n) + f" (typedef `{' '.join(str(n.type).split())[:100]}`)")
            elif k in (K.NonblockingAssignmentExpression, K.AssignmentExpression):
                lhs = str(n.left).strip()
                if lhs == name or lhs.startswith((name + "[", name + ".")):
                    assign.append(where(n))
            elif k == K.HierarchyInstantiation and n.type.valueText == name:
                inst.append(where(n))
            elif k == K.IdentifierName and n.identifier.valueText == name:
                uses.append(where(n))
        tree.root.visit(cb)
    reads = [u for u in dict.fromkeys(uses) if u not in set(assign)]
    def lst(xs, cap):
        return (", ".join(xs[:cap]) or "-") + (f" (+{len(xs) - cap} more)" if len(xs) > cap else "")
    return "\n".join([("[cached] " if cached else "") + f"symbol `{name}`",
                      f"declared:  {lst(decl, 10)}",
                      f"drivers:   {lst(assign, 30)}",
                      f"reads:     {lst(reads, 30)}",
                      f"instanced: {lst(inst, 20)}"])


if __name__ == "__main__":
    mcp.run()
