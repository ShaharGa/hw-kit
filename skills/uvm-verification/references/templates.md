# UVM templates — valid/ready stream agent

A complete, minimal environment for a DUT with one input stream (`s_*`) and one
output stream (`m_*`). Rename `stream` → your protocol. Directory layout:

```
tb/
├── stream_if.sv          interface + clocking blocks + SVA
├── stream_pkg.sv         item, sequences, driver, monitor, agent
├── env_pkg.sv            scoreboard, ref model, coverage, env, tests
├── tb_top.sv             clock/reset, DUT, config_db
└── Makefile / run.sh
```

## Interface

```systemverilog
interface stream_if #(
  parameter W = 32
) (
  input logic clk,
  input logic rst_n
);
  logic         valid;
  logic         ready;
  logic [W-1:0] data;

  // Sample-only clocking block. Drivers write the pins with nonblocking
  // assignments after a cb event. Do NOT declare clocking *outputs* here:
  // the DUT drives some of these pins, and a clockvar output may not share
  // a signal with a continuous driver (LRM 14.3; slang/Questa/VCS reject it).
  clocking cb @(posedge clk);
    default input #1step;
    input valid, ready, data;
  endclocking

  // Protocol checks live with the interface — active in every test
  property p_hold;
    @(posedge clk) disable iff (!rst_n)
      valid && !ready |=> valid && $stable(data);
  endproperty
  // Report through UVM, not $error: the test verdict counts only UVM errors
  a_hold: assert property (p_hold)
    else uvm_pkg::uvm_report_error("SVA", $sformatf("%m: valid/data dropped before handshake"));
  a_no_x: assert property (@(posedge clk) disable iff (!rst_n) valid |-> !$isunknown(data))
    else uvm_pkg::uvm_report_error("SVA", $sformatf("%m: data X/Z while valid"));
endinterface
```

## Package: item, sequences, driver, monitor, agent

```systemverilog
package stream_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------- config
  class stream_cfg extends uvm_object;
    `uvm_object_utils(stream_cfg)
    uvm_active_passive_enum is_active = UVM_ACTIVE;
    bit  is_master  = 1;          // 1: drives valid/data, 0: drives ready
    int  max_idle   = 3;          // gap / back-pressure randomization
    virtual stream_if vif;
    function new(string name = "stream_cfg"); super.new(name); endfunction
  endclass

  // ---------------- item
  class stream_item extends uvm_sequence_item;
    `uvm_object_utils(stream_item)
    rand bit [31:0] data;
    rand int unsigned delay;
    constraint c_delay { soft delay inside {[0:3]}; }

    function new(string name = "stream_item"); super.new(name); endfunction

    virtual function void do_copy(uvm_object rhs);
      stream_item t;
      super.do_copy(rhs);
      $cast(t, rhs);
      data  = t.data;
      delay = t.delay;
    endfunction
    virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
      stream_item t;
      $cast(t, rhs);
      return super.do_compare(rhs, comparer) && (data == t.data);
    endfunction
    virtual function string convert2string();
      return $sformatf("data=0x%08h delay=%0d", data, delay);
    endfunction
  endclass

  // ---------------- sequences
  class stream_rand_seq extends uvm_sequence #(stream_item);
    `uvm_object_utils(stream_rand_seq)
    rand int unsigned n = 100;
    constraint c_n { soft n inside {[50:200]}; }
    function new(string name = "stream_rand_seq"); super.new(name); endfunction
    virtual task body();
      repeat (n) begin
        req = stream_item::type_id::create("req");
        start_item(req);
        if (!req.randomize())
          `uvm_fatal("RAND", "item randomize failed")
        finish_item(req);
      end
    endtask
  endclass

  // ---------------- driver (master or ready-responder by cfg)
  class stream_driver extends uvm_driver #(stream_item);
    `uvm_component_utils(stream_driver)
    stream_cfg cfg;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    virtual task run_phase(uvm_phase phase);
      if (cfg.is_master)
        drive_master();
      else
        drive_ready();
    endtask

    task drive_master();
      cfg.vif.valid <= 1'b0;
      forever begin
        @(cfg.vif.cb iff cfg.vif.rst_n);
        seq_item_port.get_next_item(req);
        repeat (req.delay)
          @(cfg.vif.cb);
        cfg.vif.valid <= 1'b1;
        cfg.vif.data  <= req.data;
        do
          @(cfg.vif.cb);
        while (!cfg.vif.cb.ready);                    // sampled handshake
        cfg.vif.valid <= 1'b0;
        seq_item_port.item_done();
      end
    endtask

    task drive_ready();
      cfg.vif.ready <= 1'b0;
      forever begin
        @(cfg.vif.cb);
        cfg.vif.ready <= ($urandom_range(0, cfg.max_idle) != 0);
      end
    endtask
  endclass

  // ---------------- monitor
  class stream_monitor extends uvm_monitor;
    `uvm_component_utils(stream_monitor)
    stream_cfg cfg;
    uvm_analysis_port #(stream_item) ap;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    virtual function void build_phase(uvm_phase phase); ap = new("ap", this); endfunction

    virtual task run_phase(uvm_phase phase);
      forever begin
        @(cfg.vif.cb);
        if (cfg.vif.rst_n && cfg.vif.cb.valid && cfg.vif.cb.ready) begin
          stream_item t = stream_item::type_id::create("t");
          t.data = cfg.vif.cb.data;
          ap.write(t);
        end
      end
    endtask
  endclass

  typedef uvm_sequencer #(stream_item) stream_sequencer;

  // ---------------- agent
  class stream_agent extends uvm_agent;
    `uvm_component_utils(stream_agent)
    stream_cfg       cfg;
    stream_driver    drv;
    stream_sequencer sqr;
    stream_monitor   mon;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    virtual function void build_phase(uvm_phase phase);
      if (!uvm_config_db#(stream_cfg)::get(this, "", "cfg", cfg))
        `uvm_fatal("CFG", "stream_cfg not set")
      mon = stream_monitor::type_id::create("mon", this);
      mon.cfg = cfg;
      if (cfg.is_active == UVM_ACTIVE) begin
        drv = stream_driver::type_id::create("drv", this);
        sqr = stream_sequencer::type_id::create("sqr", this);
        drv.cfg = cfg;
      end
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      if (cfg.is_active == UVM_ACTIVE && cfg.is_master)
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass
endpackage
```

## Env package: scoreboard, coverage, env, tests

```systemverilog
package env_pkg;
  import uvm_pkg::*;
  import stream_pkg::*;
  import req_cov_pkg::*;               // REQ coverage registry (assets/req_cov_pkg.sv)
  `include "uvm_macros.svh"

  `uvm_analysis_imp_decl(_in)
  `uvm_analysis_imp_decl(_out)

  class scoreboard extends uvm_scoreboard;
    `uvm_component_utils(scoreboard)
    uvm_analysis_imp_in  #(stream_item, scoreboard) in_imp;
    uvm_analysis_imp_out #(stream_item, scoreboard) out_imp;
    stream_item  expected_q[$];
    int unsigned n_match;
    int unsigned n_err;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    virtual function void build_phase(uvm_phase phase);
      in_imp  = new("in_imp", this);
      out_imp = new("out_imp", this);
    endfunction

    // Reference model: replace with the spec's transfer function
    function stream_item predict(stream_item t);
      stream_item e = stream_item::type_id::create("e");
      e.copy(t);
      return e;
    endfunction

    function void write_in(stream_item t);  expected_q.push_back(predict(t)); endfunction
    function void write_out(stream_item t);
      stream_item e;
      if (expected_q.size() == 0) begin
        `uvm_error("SB", $sformatf("unexpected output %s", t.convert2string()))
        n_err++;
        return;
      end
      e = expected_q.pop_front();
      // checks: REQ-BLK-001 (data passes unmodified) — every compare is reported per REQ
      req_cov_db::get().check("REQ-BLK-001", t.compare(e));
      if (!t.compare(e)) begin
        `uvm_error("SB", $sformatf("exp %s got %s", e.convert2string(), t.convert2string()))
        n_err++;
      end else begin
        n_match++;
      end
    endfunction

    virtual function void check_phase(uvm_phase phase);
      if (expected_q.size() != 0)
        `uvm_error("SB", $sformatf("%0d items never came out", expected_q.size()))
      if (n_match == 0)                 // a run that checked nothing is a failure, not a pass
        `uvm_error("SB", "no output was compared")
    endfunction
    virtual function void report_phase(uvm_phase phase);
      `uvm_info("SB", $sformatf("matches=%0d errors=%0d", n_match, n_err), UVM_NONE)
    endfunction
  endclass

  // Functional coverage: each coverpoint/cross carries the REQ it proves, and is
  // reported to req_cov_db so cov_report.py can tell which spec features ran.
  class stream_cov extends uvm_subscriber #(stream_item);
    `uvm_component_utils(stream_cov)
    stream_item tr;                     // sampled item
    covergroup cg;
      option.per_instance = 1;
      cp_data: coverpoint tr.data {     // REQ-BLK-001
        bins zero = {0}; bins ones = {'1};
        bins low  = {[1:'hFF]}; bins mid[4] = {['h100:'hFFFF_FFFE]};
      }
    endgroup
    function new(string name, uvm_component parent); super.new(name, parent); cg = new(); endfunction
    function void write(stream_item t);  // arg name fixed by uvm_subscriber
      tr = t;
      cg.sample();
      // Event items also work where covergroups are not supported (Verilator).
      if (t.data == '1)
        req_cov_db::get().hit("REQ-BLK-001", "data_all_ones");
    endfunction
    virtual function void extract_phase(uvm_phase phase);
      req_cov_db::get().cov_pct("REQ-BLK-001", "cg.cp_data", cg.cp_data.get_inst_coverage());
    endfunction
  endclass

  // Writes this run's REQ coverage (one file per seed; cov_report.py merges them).
  // +REQ_LIST=<reqs.txt from req_trace.py --emit-reqs>  +REQ_COV_FILE=<out>
  class req_cov_reporter extends uvm_component;
    `uvm_component_utils(req_cov_reporter)
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    virtual function void build_phase(uvm_phase phase);
      string list;
      if ($value$plusargs("REQ_LIST=%s", list))
        req_cov_db::get().load_reqs(list);
      else
        `uvm_warning("REQCOV", "no +REQ_LIST: untouched REQs will not be reported as UNTESTED")
      req_cov_db::get().cover_item("REQ-BLK-001", "data_all_ones", 1);  // declare goals up front
    endfunction
    virtual function void report_phase(uvm_phase phase);
      string       path;
      int unsigned n_open;
      if (!$value$plusargs("REQ_COV_FILE=%s", path))
        path = $sformatf("req_cov_%0h.txt", $urandom);   // differs per seed; prefer +REQ_COV_FILE
      n_open = req_cov_db::get().report(path, get_full_name());
      `uvm_info("REQCOV", $sformatf("%0d REQs not tested by this run (closure is over the regression)", n_open), UVM_LOW)
    endfunction
  endclass

  class env extends uvm_env;
    `uvm_component_utils(env)
    stream_agent in_agt;
    stream_agent out_agt;
    scoreboard   sb;
    stream_cov   cov;
    req_cov_reporter req_cov;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    virtual function void build_phase(uvm_phase phase);
      in_agt  = stream_agent::type_id::create("in_agt",  this);
      out_agt = stream_agent::type_id::create("out_agt", this);
      sb      = scoreboard  ::type_id::create("sb",      this);
      cov     = stream_cov  ::type_id::create("cov",     this);
      req_cov = req_cov_reporter::type_id::create("req_cov", this);
    endfunction
    virtual function void connect_phase(uvm_phase phase);
      in_agt.mon.ap.connect(sb.in_imp);
      in_agt.mon.ap.connect(cov.analysis_export);
      out_agt.mon.ap.connect(sb.out_imp);
    endfunction
  endclass

  class base_test extends uvm_test;
    `uvm_component_utils(base_test)
    env e;
    stream_cfg in_cfg;
    stream_cfg out_cfg;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    virtual function void build_phase(uvm_phase phase);
      // Hang guard: a stuck DUT ends the test with a fatal instead of running forever.
      // Size it from the longest test (cycles x period x margin); +UVM_TIMEOUT overrides.
      uvm_root::get().set_timeout(1ms, 1);
      in_cfg  = stream_cfg::type_id::create("in_cfg");
      out_cfg = stream_cfg::type_id::create("out_cfg");
      out_cfg.is_master = 0;                          // drives m_ready
      if (!uvm_config_db#(virtual stream_if)::get(this, "", "s_vif", in_cfg.vif))
        `uvm_fatal("VIF", "s_vif not set")
      if (!uvm_config_db#(virtual stream_if)::get(this, "", "m_vif", out_cfg.vif))
        `uvm_fatal("VIF", "m_vif not set")
      uvm_config_db#(stream_cfg)::set(this, "e.in_agt",  "cfg", in_cfg);
      uvm_config_db#(stream_cfg)::set(this, "e.out_agt", "cfg", out_cfg);
      e = env::type_id::create("e", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
      stream_rand_seq seq = stream_rand_seq::type_id::create("seq");
      phase.raise_objection(this);
      if (!seq.randomize())
        `uvm_fatal("RAND", "seq randomize failed")
      seq.start(e.in_agt.sqr);
      phase.phase_done.set_drain_time(this, 200ns);
      phase.drop_objection(this);
    endtask
  endclass
endpackage
```

## Top

```systemverilog
module tb_top;
  import uvm_pkg::*;
  logic clk = 1'b0;                     // TB-only initializers
  logic rst_n = 1'b0;
  always #5ns clk = ~clk;
  initial begin
    repeat (5)
      @(posedge clk);
    rst_n = 1'b1;
  end

  stream_if s_if (clk, rst_n);
  stream_if m_if (clk, rst_n);

  dut u_dut (
    .clk, .rst_n,
    .s_valid(s_if.valid), .s_ready(s_if.ready), .s_data(s_if.data),
    .m_valid(m_if.valid), .m_ready(m_if.ready), .m_data(m_if.data)
  );

  // Waves on demand (+WAVES): FSDB for Verdi when compiled with +define+FSDB (VCS),
  // VCD otherwise. simctl.py waves sets +WAVES and +WAVES_FILE.
  initial begin : waves
    string wf;
    if ($test$plusargs("WAVES")) begin
      if (!$value$plusargs("WAVES_FILE=%s", wf))
        wf = "waves";
`ifdef FSDB
      $fsdbDumpfile({wf, ".fsdb"});
      $fsdbDumpvars(0, tb_top, "+all");
`else
      $dumpfile({wf, ".vcd"});
      $dumpvars(0, tb_top);
`endif
    end
  end

  initial begin
    uvm_config_db#(virtual stream_if)::set(null, "uvm_test_top", "s_vif", s_if);
    uvm_config_db#(virtual stream_if)::set(null, "uvm_test_top", "m_vif", m_if);
    run_test();
  end
endmodule
```

## Run commands

Through the kit (same commands for every simulator; VCS + Verdi details in
hw-flow `references/synopsys.md`):
```bash
python3 ~/.claude/skills/hw-flow/scripts/simctl.py --sim vcs compile -f tb.f --top tb_top --uvm --cov --cov-scope tb_top.u_dut
```
```bash
python3 ~/.claude/skills/hw-flow/scripts/simctl.py regress --tests base_test --seeds 30 --reqs reqs.txt
```
```bash
python3 ~/.claude/skills/hw-flow/scripts/simctl.py waves --test base_test --seed 7
```

By hand — Questa:
```bash
vlog -sv +incdir+tb tb/stream_if.sv tb/stream_pkg.sv tb/env_pkg.sv rtl/*.sv tb/tb_top.sv
vsim -c tb_top +UVM_TESTNAME=base_test -sv_seed random -coverage -do "run -all; coverage save cov.ucdb; quit"
```

VCS (+ Verdi KDB and FSDB):
```bash
vcs -full64 -sverilog -timescale=1ns/1ps -ntb_opts uvm-1.2 -cm line+cond+fsm+tgl+branch+assert -cm_dir cov.vdb -kdb -lca -debug_access+all +define+FSDB +incdir+tb <files> -top tb_top
```
```bash
./simv +UVM_TESTNAME=base_test +ntb_random_seed=7 -cm line+cond+fsm+tgl+branch+assert -cm_dir cov.vdb -cm_name base_test_s7 +WAVES
```
```bash
verdi -ssf waves.fsdb -dbdir simv.daidir &
```

Xcelium:
```bash
xrun -uvm -sv -access +r -coverage all +incdir+tb <files> -top tb_top +UVM_TESTNAME=base_test -svseed random
```
