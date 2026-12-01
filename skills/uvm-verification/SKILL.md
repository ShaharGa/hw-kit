---
name: uvm-verification
description: Build, run, and debug SystemVerilog/UVM verification — testbench architecture, agents (driver, monitor, sequencer), sequences and virtual sequences, scoreboards with reference models, functional coverage, SVA assertions and bind files, RAL register models, and regression/coverage closure. Use whenever the user asks to verify an RTL block, write a testbench or any UVM component, add coverage or assertions, implement items from a verification plan, or debug a failing simulation. Also covers lighter options (plain SV testbench, cocotb, formal with SymbiYosys) when UVM is overkill or no UVM-capable simulator is available.
---

# UVM verification

Goal: find the bugs the designer did not think of, and prove coverage closure
against a written plan. Verification is derived from the **spec**, never from
reading the RTL — otherwise the testbench inherits the design's misconceptions.

## Workflow

1. **Plan first.** Read the spec / MAS. Produce or update the verification plan
   (hw-spec-docs skill, `vplan` template): features → checks → coverage → tests,
   each with an ID traced to a spec requirement. Flag spec ambiguities as
   questions instead of guessing.
2. **Pick the methodology** that fits:
   - Block with standard interfaces, reusable, constrained-random → **UVM**.
   - Small block, quick bring-up, or no commercial simulator → **cocotb** or a
     plain self-checking SV testbench.
   - Control logic, arbiters, FIFOs, protocol properties → add **formal**
     (SymbiYosys / JasperGold / Questa Formal) alongside simulation.
3. **Architecture diagram** (in the testbench README): one agent per interface,
   active or passive; reference model + scoreboard; coverage collectors;
   virtual sequencer if more than one active agent; RAL if there are registers.
4. **Build bottom-up** from `references/templates.md`: interface → seq_item →
   driver/monitor/sequencer → agent → scoreboard/ref model → env → base test →
   tests. After each layer, elaborate with slang, which handles full UVM in
   about a second with no license (UVM source: `git clone https://github.com/accellera-official/uvm-core`):
   `python3 ~/.claude/skills/hw-flow/scripts/slang_check.py --exclude $UVM_HOME/src -- -I $UVM_HOME/src -DUVM_NO_DPI $UVM_HOME/src/uvm_pkg.sv -f tb.f --top tb_top`
   Then compile with the simulator.
5. **Assertions**: protocol checks as SVA in an interface or bind file
   (`references/coverage-sva.md`). They run in every test and in formal.
6. **Tests in order**: smoke → directed corner cases → constrained-random →
   error/back-pressure/reset-in-flight → stress.
7. **Regress and close** (read logs only through `sim_summary.py`): many seeds, merge coverage, analyse holes, add
   constraints or directed tests. Coverage has two separate parts
   (`references/coverage-closure.md`):
   - **Functional — every spec feature tested**: each check and corner item reports
     its REQ to `assets/req_cov_pkg.sv`; `cov_report.py` merges the seeds and lists
     each REQ as TESTED / PARTIAL / UNTESTED / FAILING.
   - **Code — structural**: line, branch, condition, toggle from the simulator; FSM
     state/arc from `assets/fsm_cov.sv`. Every hole reviewed; it never substitutes
     for functional coverage.
   Close on: every non-exempt REQ TESTED (or waived with reason), code coverage
   at its minimums with each hole explained, zero unexplained assertion failures.
8. **Report** pass/fail per test with seeds, coverage numbers, open bugs, and
   waivers. Never report "passing" for a run you did not execute.

## Rules and references

| File | Covers |
|---|---|
| `references/uvm-coding-rules.md` | Factory, config_db, clocking, monitors, sequences, scoreboard — read before writing any UVM class |
| `references/templates.md` | Complete stream agent + env + test + top, run commands |
| `references/templates-advanced.md`, `scripts/new_uvc.py` | UVCs are created with `new_uvc.py --name <n> --role master\|slave --out <dir>`, one role per UVC (two UVCs when both are needed). Inside: slave/responder agent (DUT requests, TB answers), reset-aware driver/monitor (reset mid-traffic), `num_agents` multi-instance env, virtual sequencer + reset/main vseqs (more than one active agent), back-pressure profile (ready/credit stress) |
| `references/coverage-sva.md` | Covergroups, SVA patterns, bind files, formal |
| `references/coverage-closure.md` | Functional (per-REQ) vs. code coverage (line/branch/condition/toggle/FSM), collection per simulator, `cov_report.py`, hole analysis |
| `assets/req_cov_pkg.sv`, `assets/fsm_cov.sv`, `assets/verilator_cov_main.cpp` | REQ coverage registry, FSM coverage bind module, Verilator main that saves coverage — copy into `tb/<blk>/` |

## Tooling

| Tool | UVM | Notes |
|---|---|---|
| slang / pyslang | Elaboration only | Fast compile check, catches LRM errors simulators may accept |
| VCS + Verdi | Full | Kit-native: `simctl.py --sim vcs` (compile/run/regress/waves/trace), URG into `cov_report.py`; hw-flow `references/synopsys.md` |
| Questa / Xcelium / Riviera-PRO | Full | Hand commands in `references/templates.md`; coverage numbers via `cov_report.py --metric` |
| Verilator ≥ 5.054 | Runs UVM 1.2/2020 | Verified on the hw-flow blocks: `--binary --timing --vpi` with Verilator's UVM 2020-3.2 package (`test_regress/t/uvm`, plus `uvm_dpi.cc`); constrained `randomize()` needs `z3` at run time (without it randomize silently returns 0). Check covergroup support in the release notes before trusting coverage numbers. Earlier 5.x: no UVM |
| Icarus Verilog | No | Use cocotb or a plain SV TB |

State which simulator was assumed. If none is available in the environment,
deliver compile-ready code plus the run command and say it was not executed.
