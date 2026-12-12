# Coverage closure: spec features vs. code coverage

Two different questions, answered by different metrics and reported in
separate sections. Never add them up and never trade one for the other.

| | Functional coverage | Code coverage |
|---|---|---|
| Question | Was every feature in the spec tested? | Which RTL did the tests exercise? |
| Derived from | The spec (REQ IDs) and the vplan | The RTL structure |
| Metrics | REQ status (checks run + items hit), covergroups, SVA `cover` | line, branch, condition/expression, toggle, FSM state, FSM transition |
| Proves | A feature was stimulated **and** checked | Nothing about correctness — finds dead, unreachable, or unstimulated logic |
| A hole means | Missing stimulus or a missing check → add a test/check | Unstimulated logic, unreachable code (bug or waiver), or a missing feature in the spec |
| Closure | 100 % of non-exempt REQs TESTED (or waived) | Every hole reviewed: covered, excluded with reason, or turned into a REQ |

100 % code coverage with untested REQs is not closure; 100 % REQs tested with a
large unexercised RTL region means the spec is missing a feature or the RTL has
dead logic — both need an answer.

## Functional: REQ coverage (`assets/req_cov_pkg.sv`)

A plain-SV registry (no UVM needed, runs in Verilator) that every checker and
coverage collector reports into, per REQ:

| Call | Where | Meaning |
|---|---|---|
| `load_reqs("reqs.txt")` | start of run | All spec REQs, from `req_trace.py --emit-reqs` — untouched REQs show as UNTESTED |
| `check(req, pass)` | every check, when evaluated | The feature was **checked** (scoreboard compare, protocol checker) |
| `cover_item(req, name, goal)` | build/start | Declare a stimulus goal for the REQ (e.g. "3rd miss while 2 refills pending", goal 5) |
| `hit(req, name)` | when the scenario happens | Count it |
| `cov_pct(req, "cg.cp", pct)` | `extract_phase` | Bridge a covergroup/coverpoint % (goal 100) |
| `report(file, run)` | `report_phase` / `final` | One result file per run |

Status per REQ, merged over the regression by `cov_report.py`:
- **TESTED** — its checks ran ≥ 1 time with 0 failures and all its items reached their goals.
- **PARTIAL** — checked, but a coverage item is below its goal (the corner was not stimulated).
- **UNTESTED** — no check for it ever ran.
- **FAILING** — a check for it failed.
- **INSPECTION / BUILD / WAIVED** — exempt (spec method or vplan waiver).

Rules:
1. Every check reports its REQ: `req_cov_db::get().check("REQ-BLK-010", got == exp);`
   A generic compare covers several REQs — report each one it really checks.
2. Every corner case in the vplan is a `cover_item` with a goal, tied to its REQ.
   Declare goals in `build_phase`, so an item that never fires shows 0/goal.
3. Covergroups carry the REQ in a comment on the coverpoint and are bridged with
   `cov_pct`; event items (`hit`) are used where covergroups are not supported
   (Verilator ignores covergroups).
4. SVA `cover property` names include the REQ number (`c_req031_third_miss`).

UVM wiring (template in `templates.md`): `req_cov_reporter` in the env loads
`+REQ_LIST=<reqs.txt>` and writes `+REQ_COV_FILE=<file>` in `report_phase`.
Plain SV / Verilator TB: call `load_reqs` in an `initial` and `report` before `$finish`.

## Code coverage

### FSM (`assets/fsm_cov.sv`)
Bind onto each FSM with its enum type and the arcs from the MAS FSM table.
It records state and arc coverage the same way in every simulator (Verilator
has no FSM coverage) and flags arcs taken that the MAS does not list.

```systemverilog
bind ctrl_fsm fsm_cov #(
  .state_e(ctrl_pkg::state_e),
  .FSM    ("ctrl_fsm"),
  .ARCS   ("IDLE>RUN,RUN>DONE,RUN>IDLE,DONE>IDLE")
) u_fsm_cov (
  .clk  (clk),
  .rst_n(rst_n),
  .state(state_q)
);
```

### Collecting per simulator

| Simulator | line | branch | condition | toggle | FSM |
|---|---|---|---|---|---|
| Verilator 5.x | `--coverage-line` | `--coverage-line` (v_branch points) | not available | `--coverage-toggle` | `fsm_cov` |
| Questa | `vsim -coverage`, `vlog +cover=sbcft` (s=statement) | b | c, e | t | f (+ `fsm_cov`) |
| VCS | `-cm line` | `branch` | `cond` | `tgl` | `fsm` |
| Xcelium | `-coverage all` (block) | branch | expression | toggle | fsm |

Verilator: `verilator --binary` (5.0x) does not save coverage — build with
`assets/verilator_cov_main.cpp` and `--cc --exe --build`; it writes
`+cov_file=<path>`. `--coverage-user` adds SVA `cover` points (reported as
functional). Commercial: read the per-metric numbers from the summary report
(`vcover report -summary`, `urg -report`, `imc -execcmd "report -summary"`) and
pass them to `cov_report.py --metric condition=812/900`.

Scope code coverage to the DUT: `cov_report.py --rtl rtl/<blk>` drops TB,
bind, and package points.

## Report: `cov_report.py` (hw-flow scripts)

```bash
python3 ~/.claude/skills/hw-flow/scripts/req_trace.py --spec docs/blk/spec.md --emit-reqs build/reqs.txt
```
```bash
python3 ~/.claude/skills/hw-flow/scripts/cov_report.py --reqs build/reqs.txt --req-cov 'runs/*/req_cov_*.txt' --vl-cov 'runs/*/cov_*.dat' --rtl rtl/blk --min line=95 --min branch=90 --min toggle=90 --min fsm_arc=100 --md reports/blk/coverage.md
```
Section 1 is the functional table per REQ; section 2 the code metrics with
their holes; the verdict is CLOSED only when every non-exempt REQ is TESTED and
each `--min` is met. Exit 0 closed, 1 holes, 2 input error.

Static vs. dynamic: `req_trace.py` proves every REQ **has** a check in the
code; `cov_report.py` proves that check **ran** and its corners were hit.

## Hole analysis — what to do with each
- UNTESTED REQ → write the stimulus (directed test or constraint) and make sure its check reports `check()`.
- PARTIAL REQ → the corner item is below goal: bias constraints or add a directed sequence.
- Line/branch hole in RTL → find which REQ the logic serves; if none, it is dead logic (designer) or a spec gap (architect); if unreachable by design, exclude with a written reason.
- Toggle hole → a constant/unstimulated bit: tie-off by design (exclude), or missing data patterns.
- Surviving mutant (`mutate.py`) → the stimulus reaches the logic but nothing checks it: add or tighten the check (scoreboard compare, assertion) that would have failed. Full coverage with a low kill rate means the testbench runs the design without checking it; close at kill rate ≥ 90%.
- FSM state/arc hole → missing scenario, or an unreachable state (bug); undeclared arc → fix the MAS table or the RTL.
