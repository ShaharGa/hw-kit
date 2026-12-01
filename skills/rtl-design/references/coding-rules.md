# RTL coding rules

Checked automatically by `rtl_style_check.py` (hw-flow skill) where marked ✓.

## Module body order — always, in every module ✓
1. **Signals** — `localparam`s and every signal declaration (see `declaration-rules.md`).
2. **Combinational logic** — `assign` and `always_comb`.
3. **Sequential logic** — `always_ff`.
4. **Module instances**.
5. **Assertions** — `` `ASSERT_STATIC `` parameter checks, then `` `ASSERT* `` / `` `ASSUME `` / `` `COVER ``.

Mark each section with a comment header (`// ---- 2. Combinational logic`), and write `none` when a section is empty.

## Sequential / combinational
6. **One signal per `always_ff`** ✓. A vector, array, or struct counts as one signal. Drive more than one only when the design requires it (e.g. a vendor RAM template), and mark the block `// multi-signal: <reason>` on its first line or the line above.
7. `always_ff` uses `<=` only; `always_comb` uses `=` only. Never mix.
   **One signal per `always_comb`**, as for `always_ff`: a vector, array or struct counts as one; a second signal gets its own block (or an `assign`). Waive only when the design requires it, with `// multi-signal: <reason>`. `rtl_style_check.py` rule `comb-single`.
   **`always_comb`: one decision per block.** A block holds either one `case` or one `if` chain, never both: no `case` inside an `if`, no `if` inside a `case` item. Case items and if branches are plain assignments; every decision term is a named signal computed on its own (an FSM item assigns a precomputed `<state>_next`). Don't read back a signal assigned earlier in the same block — that is a second signal. `rtl_style_check.py` rule `comb-mix`.
   **No grouping parentheses in logic.** A sub-expression that needs parentheses becomes its own named signal: `assign skid_keep = skid_valid_q | in_fire; assign skid_valid_d = !out_load & skid_keep;`, not `!out_load & (skid_valid_q | in_fire)`. Parentheses around a whole right-hand side are dropped (`assign empty = wptr_q == rptr_q;`). Syntax parentheses — `if (...)`, calls, casts, constant range and parameter expressions, assertions — are not grouping. `rtl_style_check.py` rule `parens`.
   **Bitwise operators only:** `|`, `&` and `~`, never `||`, `&&` and `!`, in RTL logic — reset conditions included (`if (~rst_n)`). A multi-bit operand gets an explicit reduction (`|count`, `~|count`, or `count != '0`). `|`/`&` bind tighter than `||`/`&&`: `a | b && c` becomes `(a | b) & c`. Assertion macros keep SVA syntax. `rtl_style_check.py` rule `bitwise`.
   **No `if` that only sets a constant.** `if (c) flag = 1'b1;` is the condition itself: `flag = c;`. A flag register that a condition sets or clears is a hold-mux, so synthesis keeps the enable flop: `assign err_upd = cancel | start; assign err_d = err_upd ? cancel : err_q;` — not the boolean `err_q | cancel`, which loses the enable. An `if` chain chooses between signals, not constants. `rtl_style_check.py` rule `if-const`.
   **A hold with one source is a mux:** `assign head_d = wr_head ? wdata : head_q;`, not an `always_comb` with the default `head_d = head_q;` and one `if`. `always_comb` is for several sources (an if chain or a case). Synthesis infers the same enable flop. `rtl_style_check.py` rule `hold-mux`.
   **`always_ff` only samples:** `x_q <= x_d;`, plus constants in the reset branch. Every enable, increment, mux or case goes into combinational logic that computes the next-state signal `x_d` (hold = `x_d = x_q`), and the flop samples it. Concatenation of signals (a shift register `{q[N-2:0], d}`) is wiring and may be sampled directly. Exception: a memory array keeps the RAM template — the write `if (we) mem[addr] <= wdata;` and the synchronous read `if (re) rdata_q <= mem[addr];` — because synthesis and FPGA tools infer RAM only from it. `rtl_style_check.py` rule `ff-sample`.
   **Cast only when the width or type really changes.** Never cast a parameter or a constant: synthesis sizes it from the context (`beat_q == BEATS - 1`, `cnt_q == MAX_BURST_BEATS`, `cnt_q + 1'b1`, `'0` — not `BEAT_IDX_W'(BEATS - 1)`, `CNT_W'(1)`, `W'(0)`). No cast to the width a value already has (`rdata = status_q;`), no widening cast where the assignment already extends. A cast stays only where the language or a real width change on a signal needs it: enum conversion (`state_e'(bits)`), an `int` loop index used as a narrower value (`IDX_W'(i)`). Width lint comes from slang (`-Wwidth-trunc -Wwidth-expand`), which ignores constants that fit; Verilator runs with `-Wno-WIDTHEXPAND -Wno-WIDTHTRUNC` because it flags every 32-bit parameter. `rtl_style_check.py` rule `cast-const` flags casts of literals and parameters.
8. Every `always_comb` starts with default assignments for every output it drives → no latches.
9. Every `case` has a `default`. Use `unique case` only when exclusivity is real.
10. No `initial`, `#delay`, `force`, or `fork` in synthesizable code. No plain `always` or `always_latch` ✓.
11. **Never use `generate` when `always_comb` can do it.** Per-bit/per-element logic, muxes, reductions, and loops over a vector go in an `always_comb` `for` loop. Generate blocks (`for`/`if`) only for what `always_comb` cannot express: replicating module instances and per-instance parameters (parameter checks use `` `ASSERT_STATIC ``).

## Conditional statements ✓
12. **A conditional never fits on one line.** The body of every `if`, `else`, `for`, `while`, `repeat`, `foreach`, and `case` item starts on the next line:
    ```systemverilog
    if (a == b)
      c = d;
    ```
    never `if (a == b) c = d;`. With `begin`/`end`, `begin` may share the condition's line. The `? :` operator is an expression, not a statement, and is allowed.

## Expressions ✓
13. **At most 4 operators per expression** (binary, unary, `? :`, and casts each count; constant range bounds like `[W-1:0]`, cast widths, loop headers, parameters, and assertions don't). Long conditions and arithmetic are split into named intermediate signals declared in section 1, one meaning per signal, so condition/expression coverage reports each term separately and a hole points at a named signal:
    ```systemverilog
    // not: assign launch = slice_en && !stop && (aw_beats_left_q != '0) && aw_free && w_free;
    assign aw_pending = (aw_beats_left_q != '0);
    assign can_issue  = aw_free && w_free;
    assign launch     = slice_en && !stop && aw_pending && can_issue;
    ```
    Arithmetic the same way: name each term on its own line. `rtl_style_check.py` rule `ops`.
14. **Wiring is written as wiring, never as logic.** A shift by a constant, or `&`/`|`/`^` with a constant, is only wires — write it as a concatenation or part-select so no operator (and no area or coverage term) appears:
    ```systemverilog
    left  = {node[W-1:0], 1'b1};          // not (node << 1) | 1
    gray  = {1'b0, bin[W:1]} ^ bin;       // not (bin >> 1) ^ bin
    beats = bytes_rnd[W-1:BOW];           // not bytes_rnd >> BOW
    ```
    `rtl_style_check.py` rule `wiring`.
    A part-select used as an address gets its own named signal, so the address has a name in the code and in coverage:
    ```systemverilog
    logic [AW-1:0] rd_addr;               // buffer address = low bits of rptr_q (MSB is the wrap bit)
    assign rd_addr   = rptr_q[AW-1:0];
    assign head_data = mem[rd_addr];      // not mem[rptr_q[AW-1:0]]
    ```
    `rtl_style_check.py` rule `index-select`.

## Assertions
15. **All RTL assertions go through `assert_defines.svh`** (template in `templates.md`): `` `ASSERT_STATIC `` for parameter legality, `` `ASSERT ``, `` `ASSERT_NEVER ``, `` `ASSERT_KNOWN ``, `` `ASSERT_ONEHOT0 ``, `` `ASSERT_VR_HOLD ``, `` `ASSUME ``, `` `COVER ``. Never a raw `assert property` or `if (...) $error` in RTL. Include it at the top of the file, right after the header comment.
16. Assert the module's **own** guarantees (interface holds, no X on control, FSM invariants, pointer behaviour); cover the important scenarios.
17. **Every REQ your packet marks `SVA` gets an RTL assertion, written with the code, not after review** — ordering, sticky flags, "never X after Y", state release after a drop. Put the REQ ID on the assertion line: `` `ASSERT(a_order_vc, ..., clk, !rst_n) // REQ-NOC-061 ``. `req_trace.py` checks it.

## FSMs
18. State type is an enum from the package (`state_e`); state register (`always_ff`) and next-state logic (`always_comb`) are separate.
19. Illegal/unreachable states go to a safe state. Outputs registered unless latency forbids it; grouped outputs are a struct.

## Output expectations
20. File header: purpose, parameters, latency/throughput, ASCII micro-architecture. No clock or reset lines: `clk` and `rst_n` are visible in the port list (rule `header-clk`). Clock-domain crossings are documented in the MAS and at the synchronizer.
21. Comments explain *why*, not *what*.

Declarations, types, packages, naming: `declaration-rules.md`.
