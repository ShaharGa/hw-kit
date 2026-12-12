#!/usr/bin/env python3
"""Mutation testing: does the testbench actually check results?

Injects one small bug at a time into a copy of an RTL file (flipped compare,
swapped and/or, +/- swap, changed constant, negated if, register stuck at its
old value), runs your test command on each mutant, and reports the kill rate:
the share of mutants the tests catch. A surviving mutant is a concrete gap
("nothing failed when cnt_q stopped updating") for the DV engineer to close.
Coverage says what the tests exercised; the kill rate says what they check.

The test command gets placeholders: {filelist} (a .f with the mutant swapped
in), {files} (the same as a space-separated list), {mutant} (mutated file),
{workdir} (private scratch dir per mutant). It must exit 0 when the tests pass.

usage: mutate.py --target rtl/blk/x.sv (-f blk.f | --files F..) --cmd "CMD"
                 [--top T] [-n 30] [--seed 1] [--jobs 4] [--timeout 600]
                 [--min-kill 0.9] [--drop-equivalent] [--json OUT]
exit:  0 kill rate >= --min-kill (or no gate) · 1 below · 2 error / baseline fails
"""
import argparse, json, os, random, re, shlex, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.realpath(__file__))
SKIP_LINE = re.compile(r"^\s*(module|endmodule|parameter|localparam|input|output|inout|logic|wire|reg|bit|"
                       r"int|integer|typedef|import|`|//|function|endfunction|task|endtask|genvar)\b|"
                       r"\b(ASSERT\w*|COVER|ASSUME|assert|assume|cover|property|sequence|\$display|\$error)\b")
CODE_LINE = re.compile(r"\b(assign|if|else|case|casez|unique|priority)\b|<=|\?|=")


def mask(src):
    """Copy of src with comments and strings blanked (same length), so offsets stay valid."""
    out, i, n = list(src), 0, len(src)
    while i < n:
        if src.startswith("//", i):
            j = src.find("\n", i); j = n if j < 0 else j
            out[i:j] = " " * (j - i); i = j
        elif src.startswith("/*", i):
            j = src.find("*/", i + 2); j = n if j < 0 else j + 2
            out[i:j] = [c if c == "\n" else " " for c in src[i:j]]; i = j
        elif src[i] == '"':
            j = i + 1
            while j < n and src[j] != '"':
                j += 2 if src[j] == "\\" else 1
            out[i:j + 1] = " " * (j + 1 - i); i = j + 1
        else:
            i += 1
    return "".join(out)


def bracket_depth(code):
    depth, d = [0] * len(code), 0
    for k, c in enumerate(code):
        if c == "[": d += 1
        depth[k] = d
        if c == "]": d = max(0, d - 1)
    return depth


def match_paren(code, i):
    d = 0
    for k in range(i, len(code)):
        if code[k] == "(": d += 1
        elif code[k] == ")":
            d -= 1
            if d == 0: return k
    return -1


def candidates(src):
    code = mask(src); depth = bracket_depth(code); cands = []
    line_start = [0] + [m.end() for m in re.finditer(r"\n", code)]
    def line_of(pos):
        lo, hi = 0, len(line_start) - 1
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if line_start[mid] <= pos: lo = mid
            else: hi = mid - 1
        return lo
    lines = code.split("\n")
    ok_line = [bool(CODE_LINE.search(l)) and not SKIP_LINE.search(l) for l in lines]
    def add(op, a, b, new):
        ln = line_of(a)
        if ok_line[ln] and depth[a] == 0:
            cands.append(dict(op=op, start=a, end=b, new=new, line=ln + 1, old=src[a:b]))
    prev_tok = lambda k: re.search(r"[\w)\]}']\s*$", code[max(0, k - 40):k]) is not None
    for m in re.finditer(r"==|!=", code):
        add("compare", m.start(), m.end(), "!=" if m.group() == "==" else "==")
    for m in re.finditer(r"(?<![>\-=])>=?(?![>=])", code):
        add("compare", m.start(), m.end(), ">" if m.group() == ">=" else ">=")
    for m in re.finditer(r"&&|\|\|", code):
        add("logic", m.start(), m.end(), "||" if m.group() == "&&" else "&&")
    for m in re.finditer(r"(?<![&|])[&|](?![&|=])", code):
        if prev_tok(m.start()):
            add("logic", m.start(), m.end(), "|" if m.group() == "&" else "&")
    for m in re.finditer(r"(?<![+\-])[+\-](?![+\-=:>])", code):
        if prev_tok(m.start()):
            add("arith", m.start(), m.end(), "-" if m.group() == "+" else "+")
    for m in re.finditer(r"(\d*)'([bBhHdD])([0-9a-fA-F_]+)\b|'([01])\b", code):
        if m.group(4) is not None:
            add("const", m.start(), m.end(), "'1" if m.group(4) == "0" else "'0"); continue
        w, base, val = m.group(1), m.group(2).lower(), m.group(3).replace("_", "")
        try:
            v = int(val, {"b": 2, "h": 16, "d": 10}[base])
        except ValueError:
            continue
        nv = v ^ 1 if base in "bh" else v + 1
        if w and nv >= (1 << int(w)): nv = v - 1 if v else 1
        txt = {"b": format(nv, "b"), "h": format(nv, "x"), "d": str(nv)}[base]
        add("const", m.start(), m.end(), f"{w}'{base}{txt}")
    for m in re.finditer(r"\bif\s*\(", code):
        o = m.end() - 1; c = match_paren(code, o)
        if c > 0:
            add("negate-if", o, c + 1, "(!" + src[o:c + 1] + ")")
    for m in re.finditer(r"^(\s*)([A-Za-z_]\w*(?:\[[^\]]*\])?)\s*<=\s*([^;]+);", code, re.M):
        lhs = m.group(2); rhs = m.group(3).strip()
        if rhs != lhs and not re.fullmatch(r"'?\d*'?[bhd]?[0-9a-fA-F_]*|'[01]", rhs):
            a = m.start(3); b = m.start(3) + len(m.group(3))
            add("stuck", a, b, lhs)
    seen, out = set(), []
    for c in cands:
        k = (c["start"], c["end"], c["new"])
        if k not in seen:
            seen.add(k); out.append(c)
    return out


def pick(cands, n, seed):
    rnd = random.Random(seed); byop = {}
    for c in cands: byop.setdefault(c["op"], []).append(c)
    for v in byop.values(): rnd.shuffle(v)
    out, ops = [], sorted(byop)
    while len(out) < n and any(byop.values()):
        for op in ops:
            if byop[op] and len(out) < n: out.append(byop[op].pop())
    return sorted(out, key=lambda c: c["start"])


def read_filelist(path):
    base = os.path.dirname(os.path.abspath(path)); toks = []
    for tok in shlex.split(open(path).read(), comments=True):
        if tok.startswith(("+incdir+", "+define+")):
            pre, rest = tok[:8], tok[8:]
            if pre == "+incdir+":
                rest = "+".join(os.path.abspath(os.path.join(base, os.path.expandvars(d))) for d in rest.split("+") if d)
            toks.append(pre + rest)
        elif tok.startswith("-"):
            toks.append(tok)
        else:
            toks.append(os.path.abspath(os.path.join(base, os.path.expandvars(tok))))
    return toks


def run(cmd, timeout, cwd):
    try:
        r = subprocess.run(cmd, shell=True, cwd=cwd, capture_output=True, text=True, timeout=timeout)
        return r.returncode, (r.stdout + r.stderr)[-400:]
    except subprocess.TimeoutExpired:
        return "timeout", ""


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--target", required=True, help="RTL file to mutate")
    ap.add_argument("-f", dest="filelist"); ap.add_argument("--files", nargs="*", default=[])
    ap.add_argument("--cmd", required=True); ap.add_argument("--top", help="top for the slang compile filter")
    ap.add_argument("-n", type=int, default=30); ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--jobs", type=int, default=4); ap.add_argument("--timeout", type=int, default=600)
    ap.add_argument("--min-kill", type=float); ap.add_argument("--drop-equivalent", action="store_true",
                    help="check survivors with equiv_check.py; equivalent mutants are not test gaps")
    ap.add_argument("--json"); ap.add_argument("--list", action="store_true", help="only list mutants")
    a = ap.parse_args()

    target = os.path.abspath(a.target)
    if not os.path.isfile(target): print(f"mutate: no such file {a.target}", file=sys.stderr); sys.exit(2)
    toks = read_filelist(a.filelist) if a.filelist else [os.path.abspath(f) for f in a.files]
    if target not in toks: toks.append(target)
    src = open(target, errors="replace").read()
    muts = pick(candidates(src), a.n, a.seed)
    rel = os.path.relpath(target)
    if a.list or not muts:
        for i, m in enumerate(muts): print(f"m{i:02d} {rel}:{m['line']} {m['op']:9} {m['old']!r} -> {m['new']!r}")
        if not muts: print("mutate: no mutation sites found", file=sys.stderr); sys.exit(2)
        sys.exit(0)

    tmp = tempfile.mkdtemp(prefix="mutate_")
    def stage(i, text):
        d = os.path.join(tmp, f"m{i:02d}" if i >= 0 else "orig"); os.makedirs(d, exist_ok=True)
        mf = os.path.join(d, os.path.basename(target)); open(mf, "w").write(text)
        ft = [mf if t == target else t for t in toks]
        fl = os.path.join(d, "mutant.f"); open(fl, "w").write("\n".join(ft) + "\n")
        files = " ".join(shlex.quote(t) for t in ft if not t.startswith(("+", "-")))
        cmd = a.cmd.replace("{filelist}", shlex.quote(fl)).replace("{files}", files) \
                   .replace("{mutant}", shlex.quote(mf)).replace("{workdir}", shlex.quote(d))
        return d, fl, cmd
    try:
        d, _, cmd = stage(-1, src)
        rc, tail = run(cmd, a.timeout, d)
        if rc != 0:
            print(f"mutate: baseline fails on the original RTL (rc={rc}); fix the tests first\n{tail}", file=sys.stderr)
            sys.exit(2)
        slang = os.path.join(HERE, "slang_check.py")
        def one(i):
            m = muts[i]; text = src[:m["start"]] + m["new"] + src[m["end"]:]
            d, fl, cmd = stage(i, text)
            if a.top and os.path.exists(slang):
                r = subprocess.run([sys.executable, slang, "--", "-f", fl, "--top", a.top],
                                   capture_output=True, text=True)
                if r.returncode: return i, "invalid", ""
            rc, tail = run(cmd, a.timeout, d)
            return i, ("killed" if rc != 0 else "survived"), ("timeout" if rc == "timeout" else "")
        with ThreadPoolExecutor(a.jobs) as ex:
            res = list(ex.map(one, range(len(muts))))
        for i, st, why in res:
            muts[i]["status"] = st; muts[i]["why"] = why
        if a.drop_equivalent:
            eq = os.path.join(HERE, "equiv_check.py"); mod = re.search(r"\bmodule\s+(\w+)", mask(src))
            others = [t for t in toks if t != target and not t.startswith(("+", "-"))]
            for i, m in enumerate(muts):
                if m["status"] != "survived" or not mod: continue
                mf = os.path.join(tmp, f"m{i:02d}", os.path.basename(target))
                r = subprocess.run([sys.executable, eq, "--top", mod.group(1), "--gold", target, "--gate", mf,
                                    "--timeout", "120"] + (["--extra"] + others if others else []),
                                   capture_output=True, text=True)
                if r.returncode == 0: m["status"] = "equivalent"
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    cnt = {s: sum(1 for m in muts if m["status"] == s) for s in ("killed", "survived", "equivalent", "invalid")}
    scored = cnt["killed"] + cnt["survived"]
    rate = cnt["killed"] / scored if scored else 0.0
    print(f"mutate {rel}: {len(muts)} mutants · killed {cnt['killed']} · survived {cnt['survived']} · "
          f"equivalent {cnt['equivalent']} · invalid {cnt['invalid']} · kill rate {rate:.0%}")
    for m in muts:
        if m["status"] == "survived":
            print(f"  SURVIVED {rel}:{m['line']} {m['op']:9} {m['old'].strip()!r} -> {m['new'].strip()!r}")
    if a.json:
        json.dump(dict(target=rel, kill_rate=rate, counts=cnt,
                       mutants=[{k: m[k] for k in ("line", "op", "old", "new", "status", "why")} for m in muts]),
                  open(a.json, "w"), indent=1)
    sys.exit(1 if a.min_kill is not None and rate < a.min_kill else 0)


if __name__ == "__main__":
    main()
