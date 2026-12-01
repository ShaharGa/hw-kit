# Synopsys tools in the flow (VCS, Verdi, URG, SpyGlass, VC Formal, DC)

Every flow step has an open-source default and a Synopsys equivalent. Pick the
simulator once per project: `export HW_SIM=vcs` (or `simctl.py --sim vcs`);
`simctl.py` auto-selects VCS when `vcs` is on `PATH`. slang stays the first
check on every edit in both setups — it is seconds, licence-free, and catches
LRM errors VCS may accept.

| Step | Open source | Synopsys | Kit entry point |
|---|---|---|---|
| Elaborate / fast check | slang | slang (keep it) | `slang_check.py` |
| Lint | Verilator `-Wall`, Verible | SpyGlass / VC SpyGlass `lint_rtl` | commands below |
| CDC / RDC | review + `cdc-reset.md` | SpyGlass CDC / VC SpyGlass CDC | commands below |
| Simulation, UVM | Verilator (plain SV TB) | **VCS** (`-ntb_opts uvm-1.2`) | `simctl.py compile/run/regress` |
| Waves / debug | VCD + gtkwave | **Verdi** (FSDB, KDB) | `simctl.py waves`, `simctl.py trace` |
| Code coverage | Verilator line/branch/toggle + `fsm_cov` | VCS `-cm` + **URG** | `simctl.py regress` → `cov_report.py --urg` |
| Functional coverage | `req_cov_pkg` | `req_cov_pkg` + covergroups (VCS supports them) | `cov_report.py` |
| Formal | SymbiYosys | VC Formal (FPV) | commands below |
| Synthesis sanity | Yosys (`read_slang`) | Design Compiler | commands below |
| Log digest | `sim_summary.py` (VCS formats included; licence failures → `INFRA`) | same | |

Licences: a licence failure is infrastructure, not a design bug. `sim_summary.py`
prints `INFRA`; sim-triage reports it and stops instead of bucketing it.

Flags below follow current Synopsys documentation; versions differ, so check
`vcs -help`, `urg -help`, and your site setup before first use.

## VCS

`simctl.py` builds these; shown for reference and for hand runs.

Compile (one step, UVM 1.2 shipped with VCS, coverage scoped to the DUT, Verdi KDB):
```bash
python3 ~/.claude/skills/hw-flow/scripts/simctl.py --sim vcs compile -f tb/blk/tb.f --top tb_top --uvm --cov --cov-scope tb_top.u_dut --waves
```
→ `vcs -full64 -sverilog -timescale=1ns/1ps -ntb_opts uvm-1.2 -f tb.f -top tb_top -o build/vcs/simv -cm line+cond+fsm+tgl+branch+assert -cm_dir build/vcs/cov.vdb -cm_hier cm_hier.cfg -kdb -lca -debug_access+all +define+FSDB`

- `-cm_hier` file: `+tree tb_top.u_dut` — code coverage only for the DUT.
- External UVM instead of the bundled one: drop `-ntb_opts uvm-1.2`, add `+incdir+$UVM_HOME/src $UVM_HOME/src/uvm_pkg.sv` to the filelist.
- `--waves` costs compile time and simulation speed; regressions compile without it, `simctl.py waves` re-runs a single seed with it.

Run one seed / a regression:
```bash
python3 ~/.claude/skills/hw-flow/scripts/simctl.py run --test base_test --seed 7 --reqs build/reqs.txt
```
```bash
python3 ~/.claude/skills/hw-flow/scripts/simctl.py regress --tests base_test,err_test --seeds 30 -j 8 --reqs build/reqs.txt --min line=95 --min branch=90
```
→ `simv +UVM_TESTNAME=<t> +ntb_random_seed=<n> -cm line+cond+fsm+tgl+branch+assert -cm_dir cov.vdb -cm_name <t>_s<n> +REQ_LIST=... +REQ_COV_FILE=...`, then `urg -full64 -dir cov.vdb -format text -report urgReport` and `cov_report.py --urg urgReport --urg-scope tb_top.u_dut`.

## Verdi

The TB dumps FSDB when compiled with `+define+FSDB` and run with `+WAVES`
(template: uvm-verification `references/templates.md`, `tb_top`):
```systemverilog
`ifdef FSDB
      $fsdbDumpfile({wf, ".fsdb"});
      $fsdbDumpvars(0, tb_top, "+all");
`endif
```
- `FSDB` is defined only for VCS (`simctl.py` adds it with `--waves`). Do not pass
  `-DFSDB` to slang: `$fsdbDumpvars` is a Verdi PLI task and slang reports it as unknown.
- Re-run a failing seed with waves and get the viewer command:
  `simctl.py waves --test <t> --seed <n>` → `verdi -ssf <run>/waves.fsdb -dbdir build/vcs/simv.daidir &`
  (`-dbdir` loads the KDB: source, hierarchy, drivers/loads, all linked to the waves).
- **Agents read waves as text**, never through the GUI:
  `simctl.py trace --file <run>/waves.fsdb --signals tb_top.u_dut.state_q,tb_top.u_dut.busy --from 1000 --to 2000`
  runs Verdi's `fsdbreport` and prints at most `--max` lines. Pick the window from the
  failing time in `sim_summary.py`, and the signals from the failing check.
- UVM-aware debug (transactions, component hierarchy) is opt-in: run with
  `+UVM_VERDI_TRACE=UVM_AWARE+RAL+HIER+COMPWAVE +UVM_TR_RECORD +UVM_LOG_RECORD`
  (`simctl.py run --plusarg ...`) on a VCS/Verdi version that supports it.
- The user opens Verdi; the agent hands over the exact command, the time window,
  and the signals that matter.

## URG (coverage)

`urg -full64 -dir build/vcs/cov.vdb -format text -report build/vcs/urgReport`
- `dashboard.txt`: total LINE / COND / TOGGLE / FSM / BRANCH / ASSERT scores.
- `hierarchy.txt`: per instance; `cov_report.py --urg-scope tb_top.u_dut` uses the DUT row.
- `cov_report.py --urg` maps LINE→line, COND→condition, TOGGLE→toggle, BRANCH→branch,
  FSM→fsm (VCS combines states and transitions; `fsm_cov` gives them separately);
  ASSERT goes to the functional section. Functional per-REQ status still comes from
  `req_cov_pkg` — URG does not know the spec.
- Exclusions: keep them in a Verdi/URG exclusion file (`urg -elfile excl.el`)
  next to the vplan, each with the reason (vplan §7).
- Hole lists: `build/vcs/urgReport/modN.txt` per module; read only the DUT modules.

## SpyGlass / VC SpyGlass (lint, CDC)

VC SpyGlass (`vc_static_shell -f lint.tcl`):
```tcl
set_app_var enable_lint true
configure_lint_setup -goal lint_rtl
analyze -format sverilog -vcs {-f rtl/blk/blk.f}
elaborate blk_top
check_lint
report_lint -verbose -file reports/blk/lint.rpt
```
CDC: same front, then `configure_cdc_setup`/`check_cdc`/`report_cdc` (or the SpyGlass
goals `lint/lint_rtl`, `cdc/cdc_verify_struct` via `sg_shell`). Waive in the tool's
waiver file with the reason; every CDC crossing must match the MAS CDC table.

## VC Formal (FPV)

`vcf -f fpv.tcl`:
```tcl
set_fml_appmode FPV
read_file -top blk_top -format sverilog -sva -vcs {-f rtl/blk/blk.f}
create_clock clk -period 10
create_reset rst_n -sense low
sim_run -stable
sim_save_reset
check_fv -block
report_fv -list > reports/blk/fpv.rpt
```
The `assert_defines.svh` macros are plain SVA and work unchanged; `ASSUME` becomes
an environment constraint. Use it for the REQs marked `Formal` and for the
ordering/overflow invariants marked `SVA` on small configurations.

## Design Compiler (synthesis sanity)

`dc_shell -f synth_check.tcl` (no target library needed for the latch/structure check):
```tcl
analyze -format sverilog -vcs {-f rtl/blk/blk.f}
elaborate blk_top
current_design blk_top
link
check_design > reports/blk/dc_check_design.rpt
set lat [all_registers -level_sensitive]
echo "LATCHES: [sizeof_collection $lat]"
report_reference > reports/blk/dc_reference.rpt
```
With a `target_library`/`link_library` set: `compile_ultra` then `report_area`,
`report_timing`, `report_qor`. Accept zero latches; flop count close to the MAS estimate.
