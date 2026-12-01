# Verification plan template: `<block>`

| Rev | Date | Author | Change |
|---|---|---|---|

## 1. Scope
DUT boundary, spec revision verified against, what is out of scope (and who
covers it — e.g. "CDC covered by structural CDC tool, not sim").

## 2. Methodology
Simulation (UVM / cocotb / SV), formal targets, emulation/FPGA prototyping,
simulator and version, VIP used.

## 3. Testbench architecture
```mermaid
flowchart LR
  vseq[Virtual sequencer] --> agtIn[In agent - active]
  agtIn --> dut[DUT]
  dut --> agtOut[Out agent - responder]
  agtIn -- ap --> ref[Reference model]
  ref --> sb[Scoreboard]
  agtOut -- ap --> sb
  agtIn -- ap --> cov[Coverage]
```
Components, reference-model strategy (C/DPI, SV, Python), checker placement.

## 4. Feature → check → coverage matrix

| VP ID | REQ ID | Feature | Stimulus | Check (scoreboard / SVA / formal) | Coverage item | Test(s) | Status |
|---|---|---|---|---|---|---|---|
| VP-BLK-001 | REQ-BLK-001 | Data passes unmodified | random stream | SB compare | cg_data.cp_data | rand_test | ☐ |
| VP-BLK-002 | REQ-BLK-004 | Hold data under back-pressure | random ready | SVA a_vr_stable | c_bp_burst | bp_test | ☐ |

Every check names its REQ: in the error message (`` `uvm_error("SB", "REQ-BLK-004: ...") ``),
on the assertion line, or in a comment right above a generic compare
(`// checks: REQ-BLK-020..025`). `req_trace.py` (hw-flow) proves each REQ reaches a check.

Status: ☐ not started · ◐ in progress · ☑ closed · ⚠ waived (reason in §7).

## 5. Test list
| Test | Purpose | Sequences | Config knobs | Seeds in regression |
|---|---|---|---|---|
| smoke_test | Bring-up | 10 directed items | default | 1 |

Categories to cover: smoke, directed corners, constrained-random, error
injection, reset-in-flight, back-pressure, performance/latency, stress, low-power.

## 6. Closure criteria
Functional and code coverage are reported and closed separately
(uvm-verification `references/coverage-closure.md`, `cov_report.py`).

Functional — every spec feature tested:
- Every non-exempt REQ is TESTED over the regression: its checks ran with no failure and every corner item reached its goal (or waived in §7).
- Every covergroup / SVA `cover` in §4 hit.

Code — structural, every hole reviewed:

| Metric | Minimum | Source |
|---|---|---|
| Line | 95 % | simulator |
| Branch | 90 % | simulator |
| Condition / expression | 85 % | simulator (not in Verilator) |
| Toggle | 90 % | simulator |
| FSM state / transition | 100 % / 100 % of MAS arcs | simulator or `fsm_cov` |

Every uncovered item is either covered, excluded with a reason in §7, or raised as a spec/RTL issue.

Also:
- All assertions enabled; zero failures; every cover property hit.
- Regression: N seeds × all tests, pass rate 100 % over the last K nightly runs.
- No open bugs of severity ≥ major.

## 7. Waivers and exclusions
| Item | Reason | Approved by | Date |
|---|---|---|---|

## 8. Risks and open questions
| # | Item | Owner | Resolution |
|---|---|---|---|
