#!/usr/bin/env python3
"""Check RTL against the house rules that standard linters don't cover.

Rules (see rtl-design references/coding-rules.md and declaration-rules.md):
  order     module body order: 1 signals → 2 combinational → 3 always_ff
            → 4 instances → 5 assertions
  one-place every signal declared in the top declaration block, never inside
            begin/end, generate, or procedural blocks
  one-line  one declaration / one port per line
  logic     `logic` only — no `wire`, `reg`, or other net types
  pkg-type  typedef/enum/struct only in packages
  always    plain `always` / `always_latch` not allowed
  ff-single each always_ff drives one signal; waive with a `// multi-signal: <reason>`
            comment on the always_ff line or the line above
  nettype   no `default_nettype directive in RTL files (implicit nets are caught by
            lint: Verilator -Wall IMPLICIT, slang)
  ops       an expression has at most MAX_OPS (4) operators — binary, unary, ?:,
            and casts each count; constant range bounds ([W-1:0]), cast widths,
            loop headers, parameters, and assertions are not counted. Split longer
            expressions into named intermediate signals (coverage-friendly:
            each sub-term gets its own condition/expression coverage)
  wiring    no logic operator where wiring does the job: no shift by a constant
            (`x << 1`, `x >> SHIFT`) and no &, |, ^ with a literal operand
            (`x | 1'b1`) — write a concatenation or part-select ({x, 1'b1}, x[W-1:S])
  alias     no localparam that only copies a package constant or a parameter
            (`localparam NCH = pkg::NUM_CH;`) — use pkg::NUM_CH where needed
  ptype     no int / int unsigned / integer type on a module's parameter or
            localparam (`parameter DEPTH = 16`); bit patterns keep `logic [W-1:0]`;
            package files are exempt (their constants keep their type)
  pkg-import a module imports its block's package in the header
            (`module m import blk_pkg::*;`) and uses its names without a prefix;
            flags `pkg::name` in a module that imports no package, and a prefix on
            a name from a package the module already imports
  decl-format module-level declarations (logic / localparam in the module body),
            and comment lines among them, start at column 0 with single spaces:
            `logic [W-1:0] name; // why`, no alignment padding
  port-comments trailing comments in the module port list are aligned in one
            column after the longest commented port. `--fix` rewrites both
            (whitespace only)
  port-align each port is `direction type [range] name` in columns: direction,
            type and range are each padded to the longest in the port list, so
            every name starts in the same column (no range column when no port
            has a range). `--fix` rewrites (whitespace only)
  range-num every range in a declaration (ports, signals, struct fields, typedefs,
            parameters, package constants) is built from named parameters:
            [NAME-1:0], [NAME:0], [NAME]; no other number ([6:0], [2*W-1:0], [8])
  struct-num no bit positions or sizes as numbers in struct comments
            (`// [6:4]`, `// 61 bits`): they follow from the field order and
            drift; describe what the field means instead. `--fix` removes them
  index-select a part-select used as an array index (mem[ptr_q[AW-1:0]]) gets its
            own named signal (assign rd_addr = ptr_q[AW-1:0]; ... mem[rd_addr])
  header-clk the file header comment has no clock / reset lines (Clocks :, Reset :);
            clk and rst_n are visible in the ports. `--fix` removes them
  name-num  no bit positions in names (rsvd_31_13, X_RSVD_10_8_W): name a field by
            meaning; a reserved field by its neighbours in declaration order
            (rsvd_above_<top>, rsvd_<upper>_<lower>, rsvd_below_<bottom>)
  ff-sample an always_ff only samples: `q <= d` (a signal, a select of one, or a
            constant in the reset branch). Enables, increments, muxes and case go in
            combinational logic that computes the next-state signal. Exception: a
            memory-array write (`if (we) mem[addr] <= wdata;`) keeps the RAM template
  comb-single each always_comb drives one signal (a vector/array/struct is one);
            waive with `// multi-signal: <reason>` like ff-single
  comb-mix  an always_comb uses one kind of decision: a case or an if chain,
            never both (no case inside an if, no if inside a case item)
  if-const  no if (or else) branch in combinational logic that only assigns constants
            (`if (c) flag = 1'b1;`): write the condition itself (`flag = c;`); a flag
            register that is set/cleared is a hold-mux (`err_d = upd ? set : err_q;`)
  hold-mux  a next-state signal with one source besides its hold value is a mux,
            not an always_comb with a default and a single if:
            `assign x_d = cond ? new : x_q;` (always_comb only for several sources)
  cast-const no size cast on a literal or a parameter: `cnt_q + 1'b1`, not
            `cnt_q + CNT_W'(1)`; `'0` not `W'(0)`; `beat_q == BEATS - 1`, not
            `BEAT_IDX_W'(BEATS - 1)` (the context sizes it)
  bitwise   RTL logic uses |, & and ~, never ||, && and ! (assertion macros excepted). On a
            multi-bit operand write the reduction explicitly (|vec); mind that | and &
            bind tighter than || and &&, so add parentheses when converting
  parens    no grouping parentheses in RTL expressions: a sub-expression that needs
            them becomes its own named signal; parentheses around a whole right-hand
            side are dropped. Syntax parentheses (if (...), calls, casts, constant
            range and parameter expressions, assertions) are not grouping
  flatten   no manual flattening: x[i*W +: W] / x[i*W -: W] slices a vector that is
            really an array — declare it as an array (logic [N-1:0][W-1:0] x, or an
            array of a struct type) and index it: x[i]
  cond-lines the body of if/else/for/while/repeat/foreach/case-item starts on its
            own line — never `if (a) b = c;` on one line (checked in all code,
            classes included)

usage: rtl_style_check.py [--tb] [--max N] [--max-ops N] [--fix] FILE.sv...
  --fix  rewrite module-level declarations to the decl-format rule (whitespace only),
         then check
  --tb   testbench/UVM code: check only cond-lines and one-line (ports)
exit:  0 clean, 1 violations, 2 parse failure
"""
import re
import sys
import pyslang

K = pyslang.syntax.SyntaxKind
SECTION_NAME = {1: "signals", 2: "combinational", 3: "always_ff", 4: "instances", 5: "assertions"}
DECL = {K.DataDeclaration, K.NetDeclaration, K.ParameterDeclarationStatement,
        K.TypedefDeclaration, K.GenvarDeclaration, K.ForwardTypedefDeclaration}
CHECK = {K.ConcurrentAssertionMember, K.ImmediateAssertionMember, K.ElabSystemTask,
         K.PropertyDeclaration, K.SequenceDeclaration, K.LetDeclaration}
BLOCKS = {K.SequentialBlockStatement, K.ParallelBlockStatement, K.GenerateBlock}
COND = {K.ConditionalStatement, K.ElseClause, K.ForLoopStatement, K.ForeachLoopStatement,
        K.LoopStatement, K.ForeverStatement, K.DoWhileStatement, K.StandardCaseItem,
        K.DefaultCaseItem, K.IfGenerate, K.LoopGenerate}
IDENT = re.compile(r"[A-Za-z_]\w*")
NET_KW = ("wire", "tri", "wand", "wor", "triand", "trior", "tri0", "tri1", "uwire", "supply0", "supply1")

def only_checks(node):
    """True if a generate block contains only elaboration checks / assertions."""
    found = {"other": False}
    def cb(n):
        k = getattr(n, "kind", None)
        if k in (K.HierarchyInstantiation, K.ContinuousAssign, K.AlwaysCombBlock, K.AlwaysFFBlock,
                 K.AlwaysBlock, K.DataDeclaration, K.NetDeclaration):
            found["other"] = True
            return pyslang.ast.VisitAction.Interrupt if hasattr(pyslang.ast, "VisitAction") else None
    node.visit(cb)
    return not found["other"]

KW_PAREN = re.compile(r"^\s*(?:end\s+)?(?:else\s+)?(?:unique\s+|priority\s+)?(if|for|foreach|while|repeat)\s*\(")
KW_ELSE = re.compile(r"^\s*(?:end\s+)?else\b(?!\s+if\b)\s*(.*)$")

MAX_OPS = 4
ASSIGN_KINDS = {k for k in dir(K) if k.endswith("AssignmentExpression")}
SKIP_SUBTREE = {"ParameterDeclarationStatement", "LocalParameterDeclaration", "ParameterDeclaration",
                "ConcurrentAssertionMember", "ImmediateAssertionStatement", "AssertPropertyStatement",
                "AssumePropertyStatement", "CoverPropertyStatement", "PropertyDeclaration",
                "SequenceDeclaration", "DataDeclaration", "TypedefDeclaration", "GenvarDeclaration",
                "ElabSystemTask", "CheckerDeclaration"}

def count_ops(n):
    """Operators in one expression subtree (see the 'ops' rule)."""
    if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
        return 0
    cls = type(n).__name__
    kind = str(n.kind).split(".")[-1]
    if cls == "RangeSelectSyntax":
        return 0                                   # [hi:lo] bounds are constants
    if cls == "InvocationExpressionSyntax" and str(n.left).strip().startswith("$"):
        return 0                                   # $clog2(...), $bits(...) etc.
    if cls == "CastExpressionSyntax":
        return 1 + count_ops(n.right)              # the cast width/type is not logic
    own = 0
    if cls == "BinaryExpressionSyntax" and kind not in ASSIGN_KINDS:
        own = 1
    elif cls in ("PrefixUnaryExpressionSyntax", "PostfixUnaryExpressionSyntax", "ConditionalExpressionSyntax"):
        own = 1
    total = own
    try:
        for i in range(len(n)):
            total += count_ops(n[i])
    except TypeError:
        pass
    return total

SHIFT_KINDS = {"LogicalShiftLeftExpression", "LogicalShiftRightExpression",
               "ArithmeticShiftLeftExpression", "ArithmeticShiftRightExpression"}
BITWISE_KINDS = {"BinaryAndExpression", "BinaryOrExpression", "BinaryXorExpression", "BinaryXnorExpression"}

def is_const_operand(e):
    """Literal, or an ALL_CAPS parameter name, possibly parenthesized or cast."""
    while type(e).__name__ in ("ParenthesizedExpressionSyntax", "CastExpressionSyntax"):
        e = e.expression if type(e).__name__ == "ParenthesizedExpressionSyntax" else e.right
    cls = type(e).__name__
    if cls == "LiteralExpressionSyntax":
        return True
    if cls in ("IdentifierNameSyntax", "ScopedNameSyntax"):
        text = str(e).strip()
        if not re.fullmatch(r"(?:\w+::)?\w+", text):
            return False                           # a.b[...] or a select: not a constant name
        name = text.split("::")[-1]                # pkg::NAME counts like NAME
        return name.isupper() or (name[:1].isupper() and "_" in name and name.upper() == name)
    return False

def wiring_hits(n, out):
    """Shift by a constant, or a bitwise op with a literal operand."""
    if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
        return
    cls = type(n).__name__
    if cls in ("RangeSelectSyntax",):
        return
    if cls == "CastExpressionSyntax":
        wiring_hits(n.right, out)
        return
    if cls == "BinaryExpressionSyntax":
        kind = str(n.kind).split(".")[-1]
        if kind in SHIFT_KINDS and is_const_operand(n.right):
            out.append((n, "shift by a constant is wiring — write a concatenation or part-select"))
        elif kind in BITWISE_KINDS and (is_const_operand(n.left) or is_const_operand(n.right)):
            out.append((n, "bitwise op with a constant is wiring — write a concatenation or part-select"))
    try:
        for i in range(len(n)):
            wiring_hits(n[i], out)
    except TypeError:
        pass

def expr_roots(n, sm, out):
    """Collect maximal expressions in RTL code (skipping assertions, loop headers, declarations)."""
    if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
        return
    kind = str(n.kind).split(".")[-1]
    if kind in SKIP_SUBTREE:
        return
    loc = n.location if hasattr(n, "location") else n.sourceRange.start
    if sm.isMacroLoc(loc):
        return                                     # assertion macros, `uvm_* etc.
    if kind == "ForLoopStatement":
        expr_roots(n.statement, sm, out)
        return
    if isinstance(n, pyslang.syntax.ExpressionSyntax):
        out.append(n)
        return
    try:
        for i in range(len(n)):
            expr_roots(n[i], sm, out)
    except TypeError:
        pass

def assertion_lines(src):
    """1-based lines inside `ASSERT* / `ASSUME* / `COVER* macro calls, continuation lines included."""
    lines, depth = set(), 0
    for i, raw in enumerate(src, 1):
        code = raw.split("//", 1)[0]
        if depth == 0 and re.match(r"\s*`(ASSERT|ASSUME|COVER)\w*\s*\(", code):
            depth = 0
            lines.add(i)
            depth += code.count("(") - code.count(")")
            continue
        if depth > 0:
            lines.add(i)
            depth += code.count("(") - code.count(")")
    return lines

def strip_comment(s):
    return s.split("//", 1)[0].rstrip()

def text_cond_lines(src):
    """Text pass for one-line conditionals — catches code the parser can't expand
    (e.g. undefined macros such as `uvm_fatal when include paths are missing)."""
    hits = []
    for i, raw in enumerate(src, 1):
        s = strip_comment(raw)
        m = KW_PAREN.match(s)
        if m:
            j = s.index("(", m.start(1)); depth = 0
            for k in range(j, len(s)):
                depth += s[k] == "("
                depth -= s[k] == ")"
                if depth == 0:
                    rest = s[k + 1:].strip()
                    if rest and not rest.startswith(("begin", ";")):
                        hits.append(i)
                    break
            continue
        m = KW_ELSE.match(s)
        if m and m.group(1) and not m.group(1).startswith("begin"):
            prev = " ".join(strip_comment(x) for x in src[max(0, i - 4):i - 1])
            if not re.search(r"\b(assert|assume|cover)\b", prev):   # assertion action else
                hits.append(i)
    return hits

def section(m):
    k = m.kind
    if k in DECL: return 1
    if k in (K.ContinuousAssign, K.AlwaysCombBlock, K.AlwaysBlock, K.AlwaysLatchBlock): return 2
    if k == K.AlwaysFFBlock: return 3
    if k in (K.HierarchyInstantiation, K.LoopGenerate, K.CaseGenerate, K.GenerateRegion, K.GenerateBlock):
        return 4
    if k == K.IfGenerate: return 5 if only_checks(m) else 4
    if k in CHECK: return 5
    return None   # functions, tasks, clocking, modports, initial, etc. are not ordered

DECL_KINDS = ("DataDeclaration", "ParameterDeclarationStatement", "NetDeclaration")

DECL_START = re.compile(r"\s*(?:(?:input|output|inout)\s+)?(?:logic|bit|localparam|parameter|typedef)\b")
NUM = re.compile(r"(?<![\w'])\d+(?![\w'])")

def range_nums(code):
    """Ranges in a declaration line that use a number other than the [X-1:0] idiom."""
    bad = []
    head = code.split("=", 1)[0]
    for dim in re.findall(r"\[([^\[\]]*)\]", head):
        if ":" in dim:
            hi, lo = (x.strip() for x in dim.split(":", 1))
            hi = re.sub(r"\s*-\s*1$", "", hi)
            lo = "" if lo == "0" else lo
            if NUM.search(hi) or NUM.search(lo):
                bad.append(dim.strip())
        elif NUM.search(dim):
            bad.append(dim.strip())
    return bad

def decl_fmt(raw):
    """Column 0, single spaces in the code, one space before a trailing // comment."""
    code, sep, com = raw.partition("//")
    code = re.sub(r"\s+", " ", code.strip())
    return code + (" //" + com.rstrip() if sep and not com.startswith(" ") else (" //" + com.rstrip() if sep else ""))

HDR_CLK = re.compile(r"^//\s*(?:clocks?|resets?|clock\s*/\s*reset|clk)\b[^:]*:", re.I)
HDR_LABEL = re.compile(r"^//\s*[A-Z][\w /-]*:")

def header_clk_lines(src):
    """Line numbers of clock/reset entries (with continuation lines) in the leading comment block."""
    hits, i = [], 0
    while i < len(src) and (src[i].startswith("//") or not src[i].strip()):
        if HDR_CLK.match(src[i]):
            hits.append(i + 1)
            j = i + 1
            while j < len(src) and src[j].startswith("//") and re.match(r"^//\s{4,}\S", src[j]) \
                    and not HDR_LABEL.match(src[j]) and not re.match(r"^//\s*[-=]{5,}", src[j]):
                hits.append(j + 1)
                j += 1
            i = j
            continue
        i += 1
    return hits

STRUCT_NUM = re.compile(r"\[\s*\d+\s*(?::\s*\d+\s*)?\]|\b\d+\s+bits?\b")
LEAD_POS = re.compile(r"^\s*\[\s*\d+\s*(?::\s*\d+\s*)?\]\s*")
ONLY_SIZE = re.compile(r"^\s*\d+\s+bits?\s*$")

def struct_comment_fixes(src):
    """Struct-body comments with numeric bit positions/sizes: {line: new_text or None}.
    Fixable (new_text): a leading [hi:lo] tag, or a comment that is only a size ("61 bits").
    None: a number inside the sentence; it needs a rewrite by hand."""
    fixes, depth = {}, 0
    for i, raw in enumerate(src, 1):
        code, sep, com = raw.partition("//")
        if re.search(r"\btypedef\s+struct\b", code):
            depth = 1
            continue
        if not depth:
            continue
        if "}" in code:
            depth = 0
        if not sep or not STRUCT_NUM.search(com):
            continue
        new_com = com
        if ONLY_SIZE.match(new_com):
            new_com = ""
        else:
            new_com = LEAD_POS.sub("", new_com)
        if STRUCT_NUM.search(new_com):
            fixes[i] = None
            continue
        new_com = new_com.strip()
        fixes[i] = (code + "// " + new_com) if new_com else code.rstrip()   # keep the comment column
    return fixes

RESET_PRED = re.compile(r"^[!~]?\s*\(?\s*[!~]?\s*\w*rst\w*\s*\)?$", re.I)
SIMPLE_RHS = {"IdentifierName", "ScopedName", "IdentifierSelectName", "IntegerLiteralExpression",
              "UnbasedUnsizedLiteralExpression", "IntegerVectorExpression", "MemberAccessExpression"}

def ff_sample_hits(block, memories):
    """(node, message) for logic inside an always_ff block."""
    hits = []
    def lhs_is_memory(e):
        name = re.match(r"\s*(\w+)", str(e.left))
        return bool(name) and name.group(1) in memories and "[" in str(e.left)
    def rhs_reads_memory(e):
        name = re.match(r"\s*(\w+)\s*\[", str(e.right))
        return bool(name) and name.group(1) in memories
    def assigns(n, acc):
        if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
            return
        if str(n.kind).split(".")[-1] == "NonblockingAssignmentExpression":
            acc.append(n)
            return
        try:
            for i in range(len(n)):
                assigns(n[i], acc)
        except TypeError:
            pass
    def mem_only(n):
        acc = []
        assigns(n, acc)
        return bool(acc) and all(lhs_is_memory(a) or rhs_reads_memory(a) for a in acc)   # RAM write / sync read
    def walk(n, reset_branch):
        if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
            return
        k = str(n.kind).split(".")[-1]
        if k in ("ConditionalStatement",):
            pred = str(n.predicate).strip()
            if RESET_PRED.match(pred):
                walk(n.statement, True)
                if n.elseClause is not None:
                    walk(n.elseClause.clause, False)
                return
            if mem_only(n):
                return                                  # RAM write template
            hits.append((n, f"condition ({pred}) in always_ff — compute the next value in combinational "
                            "logic and sample it"))
            return
        if k in ("CaseStatement", "ForLoopStatement", "LoopStatement", "ForeachLoopStatement"):
            if mem_only(n):
                return
            hits.append((n, f"{k.replace('Statement', '').lower()} in always_ff — move it to combinational logic"))
            return
        if k == "NonblockingAssignmentExpression":
            rk = str(n.right.kind).split(".")[-1]
            if rk == "ConcatenationExpression":         # wiring, e.g. a shift register {q[N-2:0], d}
                parts = [str(x.kind).split(".")[-1] for x in n.right.expressions
                         if not isinstance(x, pyslang.parsing.Token)]
                rk = "IdentifierName" if all(p in SIMPLE_RHS for p in parts) else rk
            if not reset_branch and not lhs_is_memory(n) and rk not in SIMPLE_RHS:
                lhs = str(n.left).strip()
                hits.append((n, f"logic in always_ff ({lhs} <= {str(n.right).strip()[:40]}) — compute "
                                f"{lhs.split('[')[0].removesuffix('_q')}_d in combinational logic and sample it"))
            return
        try:
            for i in range(len(n)):
                walk(n[i], reset_branch)
        except TypeError:
            pass
    walk(block.statement, False)
    return hits

# direction, optional type (logic / wire / var logic / user type), optional packed ranges, name, rest
PORT_RE = re.compile(r"^(\s*)(input|output|inout)\s+"
                     r"((?:var\s+)?(?:logic|wire|bit|signed|unsigned|(?:\w+::)?\w+_t)(?:\s+(?:signed|unsigned))?)?\s*"
                     r"((?:\[[^\]]*\]\s*)*?)\s*(\w+)(\s*(?:\[[^\]]*\]\s*)*[,]?\s*)$")

def layout_fixes(tree, sm, src):
    """{line: (rule, new_text)} for decl-format and port-comments (whitespace only)."""
    fixes = {}
    def setfix(ln, rule, new):
        if new != src[ln - 1]:
            fixes[ln] = (rule, new)
        else:
            fixes.pop(ln, None)
    def walk(n):
        if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
            return
        if str(n.kind).split(".")[-1] == "ModuleDeclaration":
            # 1. module-level declarations, and comment lines among them: column 0
            dl = []
            for m in n.members:
                if str(m.kind).split(".")[-1] in DECL_KINDS and not sm.isMacroLoc(m.sourceRange.start):
                    dl.extend(range(sm.getLineNumber(m.sourceRange.start), sm.getLineNumber(m.sourceRange.end) + 1))
            for ln in dl:
                setfix(ln, "decl-format", decl_fmt(src[ln - 1]))
            if dl:
                for ln in range(min(dl), max(dl) + 1):
                    if ln not in dl and src[ln - 1].lstrip().startswith("//"):
                        setfix(ln, "decl-format", src[ln - 1].strip())
            # 2. port list: trailing comments aligned in one column
            ports = getattr(getattr(n.header, "ports", None), "ports", None)
            if ports is not None:
                pl = sorted({sm.getLineNumber(p.sourceRange.start) for p in ports
                             if hasattr(p, "kind") and "Port" in str(p.kind)})
                # 2a. columns: direction, type, range, name
                parsed = {}
                for ln in pl:
                    code, sep, com = src[ln - 1].partition("//")
                    pm = PORT_RE.match(code.rstrip())
                    if pm:
                        parsed[ln] = (pm, sep + com)
                lines = {ln: src[ln - 1] for ln in pl}
                if parsed:
                    wd = max(len(pm.group(2)) for pm, _ in parsed.values())
                    wt = max(len(pm.group(3) or "") for pm, _ in parsed.values())
                    wr = max(len((pm.group(4) or "").strip()) for pm, _ in parsed.values())
                    for ln, (pm, com) in parsed.items():
                        cols = [pm.group(2).ljust(wd)]
                        if wt:
                            cols.append((pm.group(3) or "").ljust(wt))
                        if wr:
                            cols.append((pm.group(4) or "").strip().ljust(wr))
                        code = pm.group(1) + " ".join(cols) + " " + pm.group(5) + pm.group(6).strip()
                        lines[ln] = code + (" " + com if com else "")
                        if code.rstrip() != src[ln - 1].partition("//")[0].rstrip():
                            setfix(ln, "port-align", lines[ln])
                # 2b. trailing comments aligned in one column
                withc = [ln for ln in pl if "//" in lines[ln] and lines[ln].split("//", 1)[0].strip()]
                if withc:
                    col = max(len(lines[ln].split("//", 1)[0].rstrip()) for ln in withc) + 1
                    for ln in withc:
                        code, _, com = lines[ln].partition("//")
                        new_ln = code.rstrip().ljust(col) + "// " + com.strip()
                        rule = fixes[ln][0] if ln in fixes and fixes[ln][0] == "port-align" else "port-comments"
                        setfix(ln, rule, new_ln)
            return
        try:
            for i in range(len(n)):
                walk(n[i])
        except TypeError:
            pass
    walk(tree.root)
    return fixes

def decl_lines(tree, sm):
    """1-based line numbers of declarations that are direct members of a module."""
    lines = []
    def walk(n):
        if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
            return
        if str(n.kind).split(".")[-1] == "ModuleDeclaration":
            for m in n.members:
                if str(m.kind).split(".")[-1] in DECL_KINDS:
                    loc = m.sourceRange.start
                    if sm.isMacroLoc(loc):
                        continue
                    a = sm.getLineNumber(loc)
                    b = sm.getLineNumber(m.sourceRange.end)
                    lines.extend(range(a, b + 1))
            return
        try:
            for i in range(len(n)):
                walk(n[i])
        except TypeError:
            pass
    walk(tree.root)
    return sorted(set(lines))

def main():
    a = sys.argv[1:]
    mx = 50
    tb = False
    max_ops = MAX_OPS
    fix = False
    while a[:1] in (["--max"], ["--tb"], ["--max-ops"], ["--fix"]):
        if a[0] == "--tb":
            tb = True; a = a[1:]
        elif a[0] == "--fix":
            fix = True; a = a[1:]
        elif a[0] == "--max-ops":
            max_ops = int(a[1]); a = a[2:]
        else:
            mx = int(a[1]); a = a[2:]
    if not a:
        sys.exit(__doc__)
    out = []
    for f in a:
        try:
            tree = pyslang.syntax.SyntaxTree.fromFile(f)
        except Exception as e:
            print(f"{f}: cannot parse ({e})"); sys.exit(2)
        sm = tree.sourceManager
        src = open(f, errors="replace").read().splitlines()
        if fix and not tb:
            hc = header_clk_lines(src)
            if hc:
                src = [x for k, x in enumerate(src, 1) if k not in set(hc)]
                tree = pyslang.syntax.SyntaxTree.fromText("\n".join(src) + "\n")
                sm = tree.sourceManager
            sc = {k: v for k, v in struct_comment_fixes(src).items() if v is not None}
            for ln, new in sc.items():
                src[ln - 1] = new
            if sc:
                tree = pyslang.syntax.SyntaxTree.fromText("\n".join(src) + "\n")
                sm = tree.sourceManager
            fx = layout_fixes(tree, sm, src)
            changed = len(fx) + len(sc) + len(hc)
            for ln, (_, new) in fx.items():
                src[ln - 1] = new
            if changed:
                open(f, "w").write("\n".join(src) + "\n")
                tree = pyslang.syntax.SyntaxTree.fromText("\n".join(src) + "\n")   # fromFile may return the cached old text
                sm = tree.sourceManager
                print(f"{f}: layout fixed {changed} lines")
        def loc_of(n):
            return n.location if hasattr(n, "location") else n.sourceRange.start
        def line(n):
            loc = loc_of(n)
            if sm.isMacroLoc(loc):
                loc = sm.getFullyOriginalLoc(loc)
            return sm.getLineNumber(loc)
        def rep(n, rule, msg):
            if tb and rule not in ("cond-lines", "one-line"):
                return
            out.append(f"{f}:{line(n)}: {rule}: {msg}")
        if not tb:
            for i, raw in enumerate(src, 1):
                code = strip_comment(raw)
                if DECL_START.match(code) or re.match(r"\s*(?:input|output|inout)\b", code):
                    for dim in range_nums(code):
                        out.append(f"{f}:{i}: range-num: [{dim}] — use a named parameter for the width "
                                   "([NAME-1:0]); no numbers in ranges")
            for i, raw in enumerate(src, 1):
                code = strip_comment(raw)
                if DECL_START.match(code) or re.match(r"\s*(?:input|output|inout)\b", code) \
                        or re.match(r"\s*\w+(?:\s*\[[^\]]*\])*\s+\w+\s*;", code):
                    for nm in re.findall(r"\b([A-Za-z]\w*?_\d+_\d+\w*)\b", code.split("=", 1)[0]):
                        out.append(f"{f}:{i}: name-num: {nm} has bit positions in its name — name it by meaning "
                                   "(reserved: rsvd_above_<top> / rsvd_<upper>_<lower> / rsvd_below_<bottom>)")
            for ln in header_clk_lines(src):
                out.append(f"{f}:{ln}: header-clk: no clock / reset lines in the file header (--fix removes them)")
            for ln, new in sorted(struct_comment_fixes(src).items()):
                out.append(f"{f}:{ln}: struct-num: no bit positions or sizes as numbers in struct comments "
                           + ("(--fix removes them)" if new is not None else "(rewrite this comment by hand)"))
            for ln, (rule, _) in sorted(layout_fixes(tree, sm, src).items()):
                msg = ("declarations and the comments among them at column 0, single spaces, no alignment"
                       if rule == "decl-format" else "port comments aligned in one column after the longest port")
                out.append(f"{f}:{ln}: {rule}: {msg} (--fix rewrites it)")
        units = []
        tree.root.visit(lambda n: units.append(n) if getattr(n, "kind", None)
                        in (K.ModuleDeclaration, K.InterfaceDeclaration) else None)
        for u in units:
            # ports: one per line, logic only
            hdr = u.header
            if hdr.ports is not None and hasattr(hdr.ports, "ports"):
                last = None
                for p in hdr.ports.ports:
                    if not hasattr(p, "kind") or "Port" not in str(p.kind):
                        continue
                    ln = line(p)
                    if ln == last:
                        rep(p, "one-line", "one port per line")
                    last = ln
                    txt = str(p.header).split()
                    if any(w in ("reg",) + NET_KW for w in txt):
                        rep(p, "logic", f"port uses `{next(w for w in txt if w in ('reg',) + NET_KW)}` — use logic")
            # body members: order + declaration rules
            hi = 0
            for m in u.members:
                s = section(m)
                k = m.kind
                if k in (K.AlwaysBlock, K.AlwaysLatchBlock):
                    rep(m, "always", "use always_comb or always_ff")
                if k == K.TypedefDeclaration:
                    rep(m, "pkg-type", "typedef inside a module — move it to the package")
                if k in (K.DataDeclaration, K.NetDeclaration):
                    n_decl = sum(1 for d in m.declarators if type(d).__name__ == "DeclaratorSyntax")
                    if n_decl > 1:
                        rep(m, "one-line", f"{n_decl} signals in one declaration — one per line")
                    t = str(m.type).strip() if hasattr(m, "type") else ""
                    if k == K.NetDeclaration or t.startswith("reg"):
                        rep(m, "logic", "use `logic`, not wire/reg/net types")
                    if t.startswith(("enum", "struct", "union")):
                        rep(m, "pkg-type", "inline enum/struct — define the type in the package")
                if s is None:
                    continue
                if s < hi:
                    rep(m, "order", f"{SECTION_NAME[s]} after {SECTION_NAME[hi]} "
                                    f"(order: signals → combinational → always_ff → instances → assertions)")
                hi = max(hi, s)
                # declarations nested anywhere below a non-declaration member
                if s != 1:
                    nested = []
                    m.visit(lambda n: nested.append(n) if getattr(n, "kind", None)
                            in (K.DataDeclaration, K.NetDeclaration) else None)
                    for n in nested:
                        rep(n, "one-place", "signal declared inside a block — move to the top declaration block")
        # cond-lines: whole file (modules, interfaces, classes, packages)
        conds = []
        tree.root.visit(lambda n: conds.append(n) if getattr(n, "kind", None) in COND else None)
        for n in conds:
            if sm.isMacroLoc(loc_of(n.getFirstToken())):
                continue                      # generated by a macro body (e.g. assert action)
            body = None
            for attr in ("statement", "clause", "block"):
                if getattr(n, attr, None) is not None:
                    body = getattr(n, attr); break
            if body is None:
                continue
            if getattr(body, "kind", None) in BLOCKS and not sm.isMacroLoc(loc_of(body.getFirstToken())):
                continue                      # a real begin/end written in the source
            if n.kind == K.ElseClause and getattr(n.parent, "kind", None) == K.ActionBlock:
                continue                      # assertion action `else $error(...)`, not a conditional
            if n.kind == K.ElseClause and getattr(body, "kind", None) == K.ConditionalStatement:
                continue                      # `else if` — the nested if is checked itself
            anchor = (getattr(n, "closeParen", None) or getattr(n, "colon", None)
                      or getattr(n, "elseKeyword", None) or n.getFirstToken())
            if line(body) == line(anchor):
                rep(n, "cond-lines", "conditional body on the same line — put the statement on the next line")
        flagged = {o.split(":")[1] for o in out if o.startswith(f + ":") and "cond-lines" in o}
        for ln in text_cond_lines(src):
            if str(ln) not in flagged:
                out.append(f"{f}:{ln}: cond-lines: conditional body on the same line — put the statement on the next line")
        if not tb:
            # pkg-import: per module, header imports vs. qualified uses
            text = "\n".join(strip_comment(x) for x in src)
            for mm in re.finditer(r"^\s*module\s+(\w+)(.*?)^\s*endmodule\b", text, re.S | re.M):
                body = mm.group(2)
                hdr = body[:body.find(");") + 2] if ");" in body else body
                imported = set(re.findall(r"\bimport\s+(\w+)::\*", hdr))
                start = text[:mm.start()].count("\n") + 1
                seen = set()
                for q in re.finditer(r"\b(\w+)::(\w+)", body):
                    pkg = q.group(1)
                    if pkg in ("uvm_pkg", "std"):
                        continue
                    ln = start + body[:q.start()].count("\n")
                    if pkg in imported:
                        out.append(f"{f}:{ln}: pkg-import: {pkg} is imported — drop the prefix ({q.group(2)})")
                    elif not imported and pkg not in seen:
                        seen.add(pkg)
                        out.append(f"{f}:{ln}: pkg-import: import {pkg}::* in the module header "
                                   f"and drop the {pkg}:: prefixes")
            for i, raw in enumerate(src, 1):
                for mm in re.finditer(r"\b\w+\s*\[\s*(\w+(?:\.\w+)*\s*\[[^\[\]]*:[^\[\]]*\])\s*\]", strip_comment(raw)):
                    out.append(f"{f}:{i}: index-select: name the address — declare a signal for "
                               f"{mm.group(1).strip()} and index with it")
            in_assert = assertion_lines(src)
            for i, raw in enumerate(src, 1):
                code = re.sub(r'"[^"]*"', '""', strip_comment(raw))
                if i in in_assert or not code.strip():
                    continue
                for op in re.findall(r"\|\||&&", code):
                    out.append(f"{f}:{i}: bitwise: use {op[0]} instead of {op} "
                               "(explicit |vec reduction on a multi-bit operand)")
                for _ in re.findall(r"!(?!=)", code):
                    out.append(f"{f}:{i}: bitwise: use ~ instead of ! (on a multi-bit operand write ~|vec)")
            # cast-const: W'(literal)
            cast_re = re.compile(r"(?<![\w'])(\w+|\([^()]*\))'\(\s*(\d*'[sS]?[bBdDhHoO][0-9a-fA-F_xXzZ]+|'[01]|"
                                 r"(?:[A-Z][A-Z0-9_]*|\d+)(?:\s*[-+*/]\s*(?:[A-Z][A-Z0-9_]*|\d+))*)\s*\)")
            in_assert = assertion_lines(src)
            for i, raw in enumerate(src, 1):
                code = re.sub(r'"[^"]*"', '""', strip_comment(raw))
                if i in in_assert or re.match(r"\s*`", code):
                    continue
                for cm in cast_re.finditer(code):
                    out.append(f"{f}:{i}: cast-const: cast of a constant ({cm.group(0)}) — the context sizes it: "
                               "use the parameter / 1'b1 / '0 directly")
            in_assert = assertion_lines(src)
            for i, raw in enumerate(src, 1):
                code = strip_comment(raw)
                if i in in_assert:
                    continue
                for mm in re.finditer(r"\[([^\[\]]*\*[^\[\]]*)[+-]:\s*([^\]]+)\]", code):
                    out.append(f"{f}:{i}: flatten: [{mm.group(1).strip()}+: {mm.group(2).strip()}] slices a flattened "
                               "array — declare a 2D array or a struct and index it")
            in_pkg = False
            for i, raw in enumerate(src, 1):
                code = strip_comment(raw)
                if re.match(r"\s*package\b", code):
                    in_pkg = True
                elif re.match(r"\s*endpackage\b", code):
                    in_pkg = False
                if in_pkg:
                    continue                      # package constants keep their type and may alias
                if re.match(r"\s*(?:parameter|localparam)\s+(?:int|integer|shortint|longint|byte)\b", code):
                    out.append(f"{f}:{i}: ptype: drop the int/unsigned type — write `parameter NAME = value`")
                m = re.match(r"\s*localparam\b[^=;]*?\b(\w+)\s*=\s*([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)\s*[;,]", strip_comment(raw))
                if m and not re.fullmatch(r"\d+", m.group(2)):
                    out.append(f"{f}:{i}: alias: localparam {m.group(1)} only copies {m.group(2)} — "
                               f"use {m.group(2)} directly")
            for u in units:
                roots = []
                for m in u.members:
                    expr_roots(m, sm, roots)
                for r in roots:
                    hits = []
                    wiring_hits(r, hits)
                    for node, msg in hits:
                        rep(node, "wiring", msg)
                    pz = []
                    def pwalk(n, top):
                        if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
                            return
                        cls = type(n).__name__
                        if cls in ("RangeSelectSyntax", "ElementSelectSyntax"):
                            return
                        if cls == "CastExpressionSyntax":
                            pwalk(n.right.expression if type(n.right).__name__ == "ParenthesizedExpressionSyntax"
                                  else n.right, False)
                            return
                        if cls == "InvocationExpressionSyntax":
                            return
                        if cls == "ParenthesizedExpressionSyntax":
                            pz.append((n, top))
                        try:
                            for i in range(len(n)):
                                pwalk(n[i], False)
                        except TypeError:
                            pass
                    kind = str(r.kind).split(".")[-1]
                    if kind in ("AssignmentExpression", "NonblockingAssignmentExpression"):
                        pwalk(r.right, True)
                    else:
                        pwalk(r, True)
                    for node, top in pz:
                        rep(node, "parens", "parentheses around the whole expression — drop them" if top else
                            "grouping parentheses — make the grouped term a named signal")
                    c = count_ops(r)
                    if c > max_ops:
                        rep(r, "ops", f"expression has {c} operators (max {max_ops}) — split it into named "
                                      "intermediate signals declared in section 1")
            for i, raw in enumerate(src, 1):
                if re.match(r"\s*`default_nettype\b", raw):
                    out.append(f"{f}:{i}: nettype: remove `default_nettype — not used in RTL files")
        if not tb:
            memories = set(re.findall(r"^\s*\w+(?:::\w+)?\b[^;=]*?\b(\w+)\s*\[[^\]]+\]\s*;",
                                      "\n".join(strip_comment(x) for x in src), re.M))
            for u in units:
                for m in u.members:
                    if m.kind == K.AlwaysFFBlock:
                        for node, msg in ff_sample_hits(m, memories):
                            rep(node, "ff-sample", msg)
        if not tb:
            for u in units:
                for m in u.members:
                    if m.kind != K.AlwaysCombBlock:
                        continue
                    kinds = []
                    m.visit(lambda n: kinds.append(str(n.kind).split(".")[-1]) if getattr(n, "kind", None)
                            in (K.CaseStatement, K.ConditionalStatement) else None)
                    if "CaseStatement" in kinds and "ConditionalStatement" in kinds:
                        rep(m, "comb-mix", "always_comb mixes case and if — split it: one decision per block, "
                                           "decision terms as named signals")
        if not tb:
            LIT = {"IntegerLiteralExpression", "IntegerVectorExpression", "UnbasedUnsizedLiteralExpression",
                   "AssignmentPatternExpression", "SimpleAssignmentPattern", "StructuredAssignmentPattern"}
            def only_const(stmt):
                acc = []
                def w(n):
                    if n is None or not hasattr(n, "kind") or isinstance(n, pyslang.parsing.Token):
                        return
                    k = str(n.kind).split(".")[-1]
                    if k in ("ConditionalStatement", "CaseStatement", "ForLoopStatement"):
                        acc.append(None)
                        return
                    if k == "AssignmentExpression":
                        acc.append(str(n.right.kind).split(".")[-1])
                        return
                    try:
                        for i in range(len(n)):
                            w(n[i])
                    except TypeError:
                        pass
                w(stmt)
                return bool(acc) and all(a in LIT for a in acc)
            for u in units:
                for m in u.members:
                    if m.kind != K.AlwaysCombBlock:
                        continue
                    conds = []
                    m.visit(lambda n: conds.append(n) if getattr(n, "kind", None) == K.ConditionalStatement else None)
                    for c in conds:
                        branches = [c.statement] + ([c.elseClause.clause] if c.elseClause is not None else [])
                        if any(only_const(b) for b in branches if
                               str(getattr(b, "kind", "")).split(".")[-1] != "ConditionalStatement"):
                            rep(c, "if-const", "if branch only sets constants — assign the condition itself "
                                               "(flag = cond; flag register: x_d = upd ? set : x_q)")
        # hold-mux: always_comb { x = a; if (c) x = b; } is `assign x = c ? b : a;`
        hold_re = re.compile(r"^always_comb\s*begin\s*([\w.\[\]]+)\s*=\s*([^;]+);\s*"
                             r"if\s*\((.+)\)\s*(?:begin\s*)?\1\s*=\s*([^;]+);\s*(?:end\s*)?end$", re.S)
        for u in units:
            for m in u.members:
                if m.kind != K.AlwaysCombBlock:
                    continue
                txt = re.sub(r"//[^\n]*|/\*.*?\*/", "", str(m), flags=re.S).strip()
                hm = hold_re.match(txt)
                if hm and "else" not in txt:
                    x, a, c, b = (g.strip() for g in hm.groups())
                    rep(m, "hold-mux", f"default plus one if is a mux — assign {x} = {c} ? {b} : {a};")
        # ff-single: one signal per always_ff
        for u in units:
            for m in u.members:
                if m.kind != K.AlwaysFFBlock:
                    continue
                lhs = []
                m.visit(lambda n: lhs.append(n) if getattr(n, "kind", None)
                        == K.NonblockingAssignmentExpression else None)
                names = sorted({x.left.getFirstToken().valueText for x in lhs})   # first token: no comment trivia
                if len(names) > 1:
                    ln = line(m)
                    near = " ".join(src[max(0, ln - 2):ln])
                    if "multi-signal:" not in near:
                        rep(m, "ff-single", f"always_ff drives {len(names)} signals ({', '.join(names)}) — "
                                            "one per always_ff, or add `// multi-signal: <reason>`")
        # comb-single: one signal per always_comb
        if not tb:
            for u in units:
                for m in u.members:
                    if m.kind != K.AlwaysCombBlock:
                        continue
                    lhs = []
                    m.visit(lambda n: lhs.append(n) if getattr(n, "kind", None)
                            == K.AssignmentExpression else None)
                    names = sorted({x.left.getFirstToken().valueText for x in lhs})   # first token: no comment trivia
                    if len(names) > 1:
                        ln = line(m)
                        near = " ".join(src[max(0, ln - 2):ln])
                        if "multi-signal:" not in near:
                            rep(m, "comb-single", f"always_comb drives {len(names)} signals ({', '.join(names)}) — "
                                                  "one per always_comb, or add `// multi-signal: <reason>`")
    for o in out[:mx]:
        print(o)
    if len(out) > mx:
        print(f"... {len(out) - mx} more")
    print(f"rtl_style: {len(out)} violations in {len(a)} files")
    sys.exit(1 if out else 0)

if __name__ == "__main__":
    main()
