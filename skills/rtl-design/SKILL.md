---
name: rtl-design
description: Design synthesizable SystemVerilog/Verilog RTL — new blocks, FSMs, datapaths, pipelines, FIFOs, arbiters, bus interfaces (AXI, AXI-Stream, APB, valid/ready), clock-domain crossings, and parameterized IP. Use whenever the user asks to write, modify, refactor, lint, or synthesize-check RTL, a hardware module, or a .sv/.v file, or to turn a micro-architecture spec into code. Enforces synthesis-safe coding rules, reset/clock/CDC discipline, and a lint → smoke-sim → synth-check loop. Not for UVM testbenches (use uvm-verification) or spec documents (use hw-spec-docs).
---

# RTL design (SystemVerilog)

Produce RTL that is correct by construction, lint-clean, synthesizable, and
reviewable. Code is the last step, not the first.

## Workflow

Navigate existing code with the LSP tool or `sv_outline.py` (hw-flow skill)
rather than reading whole files.

1. **Pin the contract before coding.** Ports, protocol per port, clock and reset
   domains, throughput (items/cycle), latency, parameters and their legal ranges,
   error behaviour. Target is always ASIC: code for ASIC synthesis (async-assert
   reset with synchronized deassert, SRAM macros or flops, no FPGA primitives or
   attributes). Read the spec's PPA REQs (frequency, logic-level budget per
   stage, area, storage, power intent) and the MAS §B.4 PPA decision table;
   implement those decisions with `references/ppa-templates.md` and never
   re-decide them in RTL. If there is no spec, write the block's interface section
   first (hw-spec-docs skill) or ask — do not invent protocol semantics.
2. **Sketch the micro-architecture** as an ASCII diagram in the file header:
   pipeline stages, storage, FSMs, back-pressure path. Decide where `ready` is
   registered.
3. **Write the RTL** following the rules below and the templates in
   `references/templates.md`. Reuse a template before writing a primitive from
   scratch.
4. **Elaborate and lint** — zero warnings, or each waiver justified inline:
   - slang first (fast, LRM-complete, compact output; see the hw-flow skill):
     `python3 ~/.claude/skills/hw-flow/scripts/slang_check.py -- -f <blk>.f --top <top> -Wextra -Wwidth-trunc -Wwidth-expand`
   - House rules (order, declarations, `logic`, packages):
     `python3 ~/.claude/skills/hw-flow/scripts/rtl_style_check.py <files>`
   - `verilator --lint-only -Wall -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -sv <files> --top-module <top>` (width checks come from slang, which ignores constants that fit; see coding-rules rule 7)
   - `verible-verilog-lint <files>` if installed
   - SpyGlass / VC SpyGlass `lint_rtl` (and CDC for multi-clock blocks) when installed — hw-flow `references/synopsys.md`
   - When the slang-lsp plugin is active, also act on the LSP diagnostics after each edit.
5. **Smoke-simulate** with a minimal self-checking testbench (plain SV or
   cocotb) to prove the block is alive. Real verification belongs to the
   uvm-verification skill and should be written from the spec, not the RTL.
6. **Synth sanity** through Yosys's slang frontend (full SystemVerilog; the built-in
   `read_verilog -sv` mis-handles structs and packages): `yowasp-yosys -p "read_slang -j 1 -I <incdir> <files> --top <top>; synth -top <top>; select -assert-none t:$*latch*; stat"`
   (`pip install yowasp-yosys`; or a native Yosys with the yosys-slang plugin: `yosys -m slang`;
   or Design Compiler `check_design` + `all_registers -level_sensitive` — hw-flow `references/synopsys.md`).
   The WebAssembly build only sees files under the directory it starts in: run it from the
   project root, with relative paths in the command and the filelist.
   Check: no latches, no unexpected multi-driven nets, flop count roughly as
   predicted from the micro-architecture.
7. **Report**: what was built, assumptions made, deviations from spec, open
   items, and anything the verification engineer must target.

If a tool is missing, say so and give the install command — do not claim
lint/sim passed when it was not run.

## Rules — read the file for the code you are about to write

| File | Covers |
|---|---|
| `references/coding-rules.md` | Body order, one signal per always_ff, multi-line conditionals, max 4 operators per expression, wiring as wiring (no constant shifts/masks), assertion macros, FSMs |
| `references/declaration-rules.md` | One declaration per line, `logic` only, structs, packages, naming |
| `references/interface-rules.md` | valid/ready, skid buffers, AXI |
| `references/cdc-reset.md` | Clocks, resets, clock-domain crossings, synchronizers |
| `references/templates.md` | `assert_defines.svh` + vetted modules: skeleton, FSM, skid, FIFOs, synchronizers |
| `references/ppa-templates.md` | PPA coding rules + vetted modules: clock-gate wrapper, operand isolation, parameterized pipeline, shared unit with round-robin arbiter, flop/SRAM storage selector |

These rules are non-negotiable. Read the relevant file before writing code,
not after.
