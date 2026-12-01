# UVM templates — advanced: one-role UVCs, reset, virtual sequences, back-pressure

Extends `templates.md` (read it and `uvm-coding-rules.md` first). Five pieces:

| Piece | Use it when | What it gets right |
|---|---|---|
| Slave / responder agent (`uvc:slave`) | The DUT is the requester and the TB must answer (memory, completer, target) | Monitor `req_analysis_port` → sequencer `mon_req_fifo` → forever response sequence; fifo flushed on reset; bounded wait for requests; stale responses after reset dropped |
| Reset-aware driver / monitor loop (`xx_driver_base`, `xx_monitor`) | Any test that asserts reset mid-traffic | Reset kills only pin activity; `get_next_item`/`item_done` never cut, so the next `get_next_item` does not error; monitor flushes partial state |
| Multi-instance UVC env (`xx_env`) | N identical ports of one protocol | `num_agents` instances of one role, per-instance cfg objects delivered through config_db, names `agent<i>`, interfaces `<name>_vif<i>` |
| Virtual sequencer + base / reset / main vseq (`demo_pkg`) | More than one active agent, or a test that must wait for reset | Reset driven by the tb, the vseq only waits (bounded); objections only in the test; no `#` delays, no pin writes from sequences |
| Back-pressure profile (`xx_bp_profile`, `xx_slave_bp_gen`) | Ready/credit stress beyond a flat random ready | Randomized cfg object: phase kinds × short/med/long stretches, soft named constraints, limits from cfg; outstanding count kept from handshakes, stall bounded |

## Generating a UVC

A UVC has exactly one role. Generate it from the marked blocks below:

```bash
python3 ~/.claude/skills/uvm-verification/scripts/new_uvc.py --name mem --role slave --out tb/mem_uvc
```

The script writes the `uvc:common` blocks plus the chosen role's blocks, replaces `xx`/`XX`
with the name (`xx_slave_agent` → `mem_slave_agent`, `XX_BP_B2B` → `MEM_BP_B2B`), adds the
role's files at the `// uvc:role-includes` line of `<name>_pkg.sv`, and refuses to overwrite.
An env that needs both roles of a protocol generates two UVCs (e.g. `cpu` master, `mem` slave),
as the demo at the end does. Compile with `-F <dir>/<name>.f` (paths relative to the file).

Config flow: the test builds `<name>_env_cfg`, sets `num_agents`, calls `build_instances()`,
tunes `agent_cfg[i]`, and sets it with config_db for the env; the env gets each interface
(`<name>_vif<i>`), passes `agent_cfg[i]` to `agent<i>` through config_db (type `xx_cfg`, key
`cfg`), and each agent passes it down the same way. Slave components fetch it with
`xx_slave_cfg::get_cfg(this)`, which checks the role type.

## Common blocks (every UVC)

Interface: one sample-only clocking block per user (`mon_cb`, `mst_cb`, `slv_cb`), SVA reporting through UVM.

<!-- uvc:common xx_if.sv -->
```systemverilog
// xx request/response port. Requests flow master -> slave (req_*), responses
// slave -> master (rsp_*); both channels are valid/ready.
interface xx_if #(
  parameter int W = 32
) (
  input logic clk,
  input logic rst_n
);
  logic         req_vld;
  logic         req_rdy;
  logic [W-1:0] req_data;
  logic         rsp_vld;
  logic         rsp_rdy;
  logic [W-1:0] rsp_data;

  // Sample-only clocking blocks, one per user. Drivers write pins with
  // nonblocking assignments after their cb event; no clocking outputs, because
  // the DUT drives the other half of the pins (LRM 14.3).
  clocking mon_cb @(posedge clk);        // monitor: everything
    default input #1step;
    input rst_n, req_vld, req_rdy, req_data, rsp_vld, rsp_rdy, rsp_data;
  endclocking
  clocking mst_cb @(posedge clk);        // master driver: what the slave returns
    default input #1step;
    input rst_n, req_rdy, rsp_vld, rsp_data;
  endclocking
  clocking slv_cb @(posedge clk);        // slave driver + back-pressure: both handshakes
    default input #1step;
    input rst_n, req_vld, req_rdy, req_data, rsp_vld, rsp_rdy;
  endclocking

  a_req_hold: assert property (@(posedge clk) disable iff (!rst_n)
                               req_vld && !req_rdy |=> req_vld && $stable(req_data))
    else uvm_pkg::uvm_report_error("SVA", $sformatf("%m: request dropped before handshake"));
  a_rsp_hold: assert property (@(posedge clk) disable iff (!rst_n)
                               rsp_vld && !rsp_rdy |=> rsp_vld && $stable(rsp_data))
    else uvm_pkg::uvm_report_error("SVA", $sformatf("%m: response dropped before handshake"));
endinterface
```

<!-- uvc:common xx_item.sv -->
```systemverilog
`ifndef XX_ITEM_SV
`define XX_ITEM_SV
// Request (master side) or response (slave side), by the agent that carries it.
class xx_item extends uvm_sequence_item;
  `uvm_object_utils(xx_item)
  rand bit [31:0]   data;
  rand int unsigned delay;      // idle cycles before the driver presents it
  bit               aborted;    // reset cut it short; drivers skip items that arrive aborted
  constraint c_delay { soft delay <= 4; }

  function new(string name = "xx_item");
    super.new(name);
  endfunction

  virtual function void do_copy(uvm_object rhs);
    xx_item t;
    super.do_copy(rhs);
    $cast(t, rhs);
    data    = t.data;
    delay   = t.delay;
    aborted = t.aborted;
  endfunction
  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    xx_item t;
    $cast(t, rhs);
    return super.do_compare(rhs, comparer) && (data == t.data);
  endfunction
  virtual function string convert2string();
    return $sformatf("data=0x%08h delay=%0d aborted=%0b", data, delay, aborted);
  endfunction
endclass
`endif
```

<!-- uvc:common xx_cfg.sv -->
```systemverilog
`ifndef XX_CFG_SV
`define XX_CFG_SV
// Per-instance agent config, shared by both roles. The env delivers one per
// agent through config_db (key "cfg", type xx_cfg); the agent passes it down
// the same way. A role may extend it with its own knobs.
class xx_cfg extends uvm_object;
  `uvm_object_utils(xx_cfg)
  virtual xx_if           vif;
  uvm_active_passive_enum is_active       = UVM_ACTIVE;
  int unsigned            max_wait_cycles = 1000;  // any wait on the DUT (ready, response) gives up here

  function new(string name = "xx_cfg");
    super.new(name);
  endfunction
endclass
`endif
```

Reset-aware monitor (piece 2): one sampling loop per reset period, killed on reset, `flush()` after.

<!-- uvc:common xx_monitor.sv -->
```systemverilog
`ifndef XX_MONITOR_SV
`define XX_MONITOR_SV
// Passive, role-independent. One sampling loop per reset period: reset kills
// it and flushes half-collected state; it restarts on release.
class xx_monitor extends uvm_monitor;
  `uvm_component_utils(xx_monitor)
  xx_cfg                       cfg;
  uvm_analysis_port #(xx_item) req_analysis_port;  // accepted requests (feeds the slave responder)
  uvm_analysis_port #(xx_item) rsp_analysis_port;  // accepted responses
  xx_item                      pending_q[$];       // requests waiting for their response

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(xx_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("CFG", "xx_cfg not set")
    req_analysis_port = new("req_analysis_port", this);
    rsp_analysis_port = new("rsp_analysis_port", this);
  endfunction

  virtual task run_phase(uvm_phase phase);
    forever begin
      wait (cfg.vif.rst_n === 1'b1);
      fork
        begin : guard                    // isolates the disable fork below
          fork
            sample_loop();
            wait (cfg.vif.rst_n !== 1'b1);
          join_any
          disable fork;
        end
      join
      flush();
    end
  endtask

  virtual task sample_loop();
    xx_item t;
    forever begin
      @(cfg.vif.mon_cb);
      if (cfg.vif.mon_cb.req_vld && cfg.vif.mon_cb.req_rdy) begin
        t      = xx_item::type_id::create("req");
        t.data = cfg.vif.mon_cb.req_data;
        pending_q.push_back(t);
        req_analysis_port.write(t);
      end
      if (cfg.vif.mon_cb.rsp_vld && cfg.vif.mon_cb.rsp_rdy) begin
        t      = xx_item::type_id::create("rsp");
        t.data = cfg.vif.mon_cb.rsp_data;
        if (pending_q.size() == 0)
          `uvm_error("MON", $sformatf("response with no request outstanding: %s", t.convert2string()))
        else
          void'(pending_q.pop_front());
        rsp_analysis_port.write(t);
      end
    end
  endtask

  virtual function void flush();
    if (pending_q.size() != 0)
      `uvm_info("RST", $sformatf("reset dropped %0d requests without response", pending_q.size()), UVM_MEDIUM)
    pending_q.delete();
  endfunction
endclass
`endif
```

Reset-aware driver base (piece 2). The naive loop forks `get_next_item → drive → item_done`
on reset release and `disable fork`s it on reset. When reset lands while the driver is in
`get_next_item` or mid-item, the sequencer is left holding a requested item, so the next
`get_next_item` reports "called twice" or the sequence hangs in `finish_item`. Here only the
pin activity is killed and every item gets its `item_done()`, marked `aborted`.

<!-- uvc:common xx_driver_base.sv -->
```systemverilog
`ifndef XX_DRIVER_BASE_SV
`define XX_DRIVER_BASE_SV
// Reset-aware driver loop, shared by both roles.
// get_next_item / item_done stay OUTSIDE the part that reset kills. Killing a
// driver blocked in get_next_item leaves the sequencer believing an item is
// requested: the next get_next_item errors ("called twice") or the sequence
// hangs in finish_item. Here reset kills only the pin activity; the in-flight
// item is completed with item_done() and marked aborted.
// (Alternative: kill the whole loop and have the agent call
// sequencer.stop_sequences(), which clears the sequencer state, then restart
// its sequences. Use one of the two; never kill the loop without either.)
// Abstract, so not factory-registered; the role drivers are.
virtual class xx_driver_base extends uvm_driver #(xx_item);
  xx_cfg cfg;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(xx_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("CFG", "xx_cfg not set")
  endfunction

  pure virtual task drive_item(xx_item t);   // pins through NBAs after cfg.vif.<role>_cb events
  pure virtual task drive_idle();            // reset values of the pins this driver owns

  virtual task run_phase(uvm_phase phase);
    drive_idle();
    forever begin
      if (cfg.vif.rst_n !== 1'b1) begin     // never fetch while in reset
        wait (cfg.vif.rst_n === 1'b1);
        @(cfg.vif.mon_cb);
      end
      seq_item_port.get_next_item(req);
      if (!req.aborted)
        drive_or_abort(req);
      seq_item_port.item_done();             // always: the sequencer never holds a half-done item
    end
  endtask

  // Drive one item. Reset kills the pin activity, returns the pins to idle and
  // marks the item aborted (the sequence reads req.aborted after finish_item).
  task drive_or_abort(xx_item t);
    bit done;
    fork
      begin : guard
        fork
          begin
            drive_item(t);
            done = 1'b1;
          end
          wait (cfg.vif.rst_n !== 1'b1);
        join_any
        disable fork;
      end
    join
    if (!done) begin
      t.aborted = 1'b1;
      drive_idle();
      `uvm_info("RST", $sformatf("item aborted by reset: %s", t.convert2string()), UVM_MEDIUM)
    end
  endtask
endclass
`endif
```

Multi-instance env (piece 3): `num_agents` instances of the generated role.

<!-- uvc:common xx_env.sv -->
```systemverilog
`ifndef XX_ENV_SV
`define XX_ENV_SV
// num_agents instances of this UVC's one role. xx_agent / xx_agent_cfg are
// typedefs from the role's agent file. An env that needs both roles
// instantiates two UVCs (one generated per role).
class xx_env_cfg extends uvm_object;
  `uvm_object_utils(xx_env_cfg)
  int unsigned num_agents = 1;
  xx_agent_cfg agent_cfg[];              // one per instance; tune after build_instances()

  function new(string name = "xx_env_cfg");
    super.new(name);
  endfunction

  // Call after setting num_agents, before tuning agent_cfg[i].
  function void build_instances();
    agent_cfg = new[num_agents];
    foreach (agent_cfg[i])
      agent_cfg[i] = xx_agent_cfg::type_id::create($sformatf("agent_cfg%0d", i));
  endfunction
endclass

class xx_env extends uvm_env;
  `uvm_component_utils(xx_env)
  xx_env_cfg cfg;
  xx_agent   agent[];

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    string name;
    super.build_phase(phase);
    if (!uvm_config_db#(xx_env_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("CFG", "xx_env_cfg not set")
    if (cfg.agent_cfg.size() != cfg.num_agents)
      `uvm_fatal("CFG", "call xx_env_cfg::build_instances() after setting num_agents")
    agent = new[cfg.num_agents];
    foreach (agent[i]) begin
      name = $sformatf("agent%0d", i);
      // The tb publishes one interface per instance: "xx_vif0", "xx_vif1", ...
      if (cfg.agent_cfg[i].vif == null) begin
        if (!uvm_config_db#(virtual xx_if)::get(this, "", $sformatf("xx_vif%0d", i), cfg.agent_cfg[i].vif))
          `uvm_fatal("VIF", $sformatf("xx_vif%0d not set", i))
      end
      uvm_config_db#(xx_cfg)::set(this, name, "cfg", cfg.agent_cfg[i]);
      agent[i] = xx_agent::type_id::create(name, this);
    end
  endfunction
endclass
`endif
```

Package: the generator adds the role's files after `// uvc:role-includes`; the item is included once.

<!-- uvc:common xx_pkg.sv -->
```systemverilog
`ifndef XX_PKG_SV
`define XX_PKG_SV
package xx_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "xx_item.sv"
  `include "xx_cfg.sv"
  `include "xx_monitor.sv"
  `include "xx_driver_base.sv"
  // uvc:role-includes
  `include "xx_env.sv"
endpackage
`endif
```

<!-- uvc:common xx.f -->
```text
+incdir+.
xx_if.sv
xx_pkg.sv
```

## Master blocks (`--role master`)

<!-- uvc:master xx_master_sequencer.sv -->
```systemverilog
`ifndef XX_MASTER_SEQUENCER_SV
`define XX_MASTER_SEQUENCER_SV
class xx_master_sequencer extends uvm_sequencer #(xx_item);
  `uvm_component_utils(xx_master_sequencer)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass
`endif
```

<!-- uvc:master xx_master_seq_lib.sv -->
```systemverilog
`ifndef XX_MASTER_SEQ_LIB_SV
`define XX_MASTER_SEQ_LIB_SV
// No objections here: the test (or its top virtual sequence) owns them.
class xx_master_rand_seq extends uvm_sequence #(xx_item);
  `uvm_object_utils(xx_master_rand_seq)
  rand int unsigned n;
  int unsigned      n_aborted;           // items reset cut short
  constraint c_n { soft n inside {[10:50]}; }

  function new(string name = "xx_master_rand_seq");
    super.new(name);
  endfunction

  virtual task body();
    repeat (n) begin
      req = xx_item::type_id::create("req");
      start_item(req);
      if (!req.randomize())
        `uvm_fatal("RAND", "request randomize failed")
      finish_item(req);
      if (req.aborted)
        n_aborted++;
    end
  endtask
endclass
`endif
```

<!-- uvc:master xx_master_driver.sv -->
```systemverilog
`ifndef XX_MASTER_DRIVER_SV
`define XX_MASTER_DRIVER_SV
// Drives req_vld/req_data per item; accepts every response (rsp_rdy high out of reset).
class xx_master_driver extends xx_driver_base;
  `uvm_component_utils(xx_master_driver)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    fork
      super.run_phase(phase);
      drive_rsp_rdy();
    join
  endtask

  virtual task drive_idle();
    cfg.vif.req_vld  <= 1'b0;
    cfg.vif.req_data <= '0;
  endtask

  virtual task drive_item(xx_item t);
    int unsigned n;
    repeat (t.delay)
      @(cfg.vif.mst_cb);
    cfg.vif.req_vld  <= 1'b1;
    cfg.vif.req_data <= t.data;
    do begin
      @(cfg.vif.mst_cb);
      n++;
      if (n > cfg.max_wait_cycles)
        `uvm_fatal("TMO", $sformatf("req_rdy low for %0d cycles: %s", n, t.convert2string()))
    end while (!cfg.vif.mst_cb.req_rdy);
    cfg.vif.req_vld <= 1'b0;
  endtask

  task drive_rsp_rdy();
    cfg.vif.rsp_rdy <= 1'b0;
    forever begin
      @(cfg.vif.mst_cb);
      cfg.vif.rsp_rdy <= (cfg.vif.rst_n === 1'b1);
    end
  endtask
endclass
`endif
```

<!-- uvc:master xx_master_agent.sv -->
```systemverilog
`ifndef XX_MASTER_AGENT_SV
`define XX_MASTER_AGENT_SV
class xx_master_agent extends uvm_agent;
  `uvm_component_utils(xx_master_agent)
  xx_cfg              cfg;
  xx_monitor          mon;
  xx_master_sequencer sqr;
  xx_master_driver    drv;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(xx_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("CFG", "xx_cfg not set")
    uvm_config_db#(xx_cfg)::set(this, "*", "cfg", cfg);   // children get it the same way
    mon = xx_monitor::type_id::create("mon", this);
    if (cfg.is_active == UVM_ACTIVE) begin
      sqr = xx_master_sequencer::type_id::create("sqr", this);
      drv = xx_master_driver::type_id::create("drv", this);
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    if (cfg.is_active == UVM_ACTIVE)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass

// Role binding used by xx_env
typedef xx_master_agent xx_agent;
typedef xx_cfg          xx_agent_cfg;
`endif
```

## Slave blocks (`--role slave`)

Back-pressure profile (piece 5): a randomized cfg object. `c_kind` picks the phase kind from
the weights, `c_shape` gives each kind its default on/off stretch shape (soft, so tests and
limits win), `c_legal` enforces `max_cycles`. Override per test by setting weights or limits,
`bp.c_shape.constraint_mode(0)` plus inline constraints, or a factory override.

<!-- uvc:slave xx_slave_bp_profile.sv -->
```systemverilog
`ifndef XX_SLAVE_BP_PROFILE_SV
`define XX_SLAVE_BP_PROFILE_SV
// ---------------- back-pressure delay profile (randomized config object)
// One stretch distribution: pick short / med / long by weight, then a length
// in [lo, hi] of that class. Index 0 = short, 1 = med, 2 = long.
class xx_dly_dist extends uvm_object;
  `uvm_object_utils(xx_dly_dist)
  rand int unsigned w  [3];
  rand int unsigned lo [3];
  rand int unsigned hi [3];
  int unsigned      max_cycles = 64;     // limit, copied from the profile before randomize

  constraint c_legal {
    w.sum() > 0;
    foreach (w[i])
    {
      w[i]  <= 100;
      lo[i] <= hi[i];
      hi[i] <= max_cycles;
    }
  }

  function new(string name = "xx_dly_dist");
    super.new(name);
  endfunction

  // Length of the next stretch, in cycles.
  function int unsigned next();
    int unsigned r;
    r = $urandom_range(w.sum() - 1, 0);
    foreach (w[i]) begin
      if (r < w[i])
        return $urandom_range(hi[i], lo[i]);
      r -= w[i];
    end
    return lo[0];                        // not reached: c_legal keeps w.sum() > 0
  endfunction
endclass

typedef enum int unsigned {
  XX_BP_B2B,                             // ready always high
  XX_BP_SHORT_BURST,                     // short ready windows, mostly medium gaps
  XX_BP_TYPICAL,                         // long ready windows, short gaps
  XX_BP_MOSTLY_SHORT,                    // mostly short windows
  XX_BP_MOSTLY_LONG                      // mostly long windows, longer gaps
} xx_bp_kind_e;

// A phase is one kind of back-pressure held for items_per_phase accepted
// requests; then the generator randomizes the profile again.
// Tests tune the weights and limits, or disable c_shape and constrain the
// stretches directly.
class xx_bp_profile extends uvm_object;
  `uvm_object_utils(xx_bp_profile)
  rand xx_bp_kind_e kind;
  rand xx_dly_dist  on_dly;              // cycles req_rdy stays high
  rand xx_dly_dist  off_dly;             // cycles req_rdy stays low

  int unsigned w_b2b           = 10;     // phase-kind weights (0 removes a kind)
  int unsigned w_short_burst   = 10;
  int unsigned w_typical       = 60;
  int unsigned w_mostly_short  = 10;
  int unsigned w_mostly_long   = 10;
  int unsigned max_cycles      = 64;     // longest on or off stretch
  int unsigned items_per_phase = 200;    // accepted requests per phase

  // Default shapes, [kind][short, med, long]. Soft: limits and tests win.
  localparam int unsigned ON_W  [5][3] = '{'{0, 10, 90}, '{100, 0, 0}, '{10, 15, 75}, '{65, 25, 10}, '{20, 25, 55}};
  localparam int unsigned ON_LO [5][3] = '{'{1, 16, 32}, '{1, 3, 8},   '{1, 4, 10},   '{1, 5, 10},   '{1, 5, 10}};
  localparam int unsigned ON_HI [5][3] = '{'{2, 31, 64}, '{2, 7, 16},  '{3, 9, 20},   '{2, 7, 14},   '{2, 7, 14}};
  localparam int unsigned OFF_W [5][3] = '{'{100, 0, 0}, '{5, 75, 20}, '{75, 15, 10}, '{15, 55, 30}, '{15, 45, 40}};
  localparam int unsigned OFF_LO[5][3] = '{'{0, 0, 0},   '{1, 6, 10},  '{1, 3, 7},    '{1, 6, 10},   '{1, 6, 10}};
  localparam int unsigned OFF_HI[5][3] = '{'{0, 0, 0},   '{2, 8, 12},  '{2, 6, 15},   '{2, 8, 12},   '{2, 8, 12}};

  constraint c_kind {
    kind dist {
      XX_BP_B2B          := w_b2b,
      XX_BP_SHORT_BURST  := w_short_burst,
      XX_BP_TYPICAL      := w_typical,
      XX_BP_MOSTLY_SHORT := w_mostly_short,
      XX_BP_MOSTLY_LONG  := w_mostly_long
    };
  }
  constraint c_shape {
    foreach (on_dly.w[i])
    {
      soft on_dly.w[i]   == ON_W[kind][i];
      soft on_dly.lo[i]  == ON_LO[kind][i];
      soft on_dly.hi[i]  == ON_HI[kind][i];
      soft off_dly.w[i]  == OFF_W[kind][i];
      soft off_dly.lo[i] == OFF_LO[kind][i];
      soft off_dly.hi[i] == OFF_HI[kind][i];
    }
  }

  function new(string name = "xx_bp_profile");
    super.new(name);
    on_dly  = xx_dly_dist::type_id::create("on_dly");
    off_dly = xx_dly_dist::type_id::create("off_dly");
  endfunction

  function void pre_randomize();
    on_dly.max_cycles  = max_cycles;
    off_dly.max_cycles = max_cycles;
  endfunction

  virtual function string convert2string();
    return $sformatf("%s on{w=%p lo=%p hi=%p} off{w=%p lo=%p hi=%p}", kind.name(),
                     on_dly.w, on_dly.lo, on_dly.hi, off_dly.w, off_dly.lo, off_dly.hi);
  endfunction
endclass
`endif
```

<!-- uvc:slave xx_slave_cfg.sv -->
```systemverilog
`ifndef XX_SLAVE_CFG_SV
`define XX_SLAVE_CFG_SV
class xx_slave_cfg extends xx_cfg;
  `uvm_object_utils(xx_slave_cfg)
  int unsigned  idle_timeout_cycles = 20000;  // longest legal gap between requests (out of reset)
  int unsigned  max_rsp_delay       = 8;      // upper limit for the response's xx_item.delay
  int unsigned  max_outstanding     = 4;      // requests accepted without a response (>= 1)
  xx_bp_profile bp;                           // req_rdy back-pressure profile

  function new(string name = "xx_slave_cfg");
    super.new(name);
    bp = xx_bp_profile::type_id::create("bp");
  endfunction

  // config_db carries the base type; slave components fetch and check the role type here.
  static function xx_slave_cfg get_cfg(uvm_component c);
    xx_cfg base;
    if (!uvm_config_db#(xx_cfg)::get(c, "", "cfg", base))
      `uvm_fatal("CFG", $sformatf("%s: xx_cfg not set", c.get_full_name()))
    if (!$cast(get_cfg, base))
      `uvm_fatal("CFG", $sformatf("%s: cfg is not an xx_slave_cfg", c.get_full_name()))
  endfunction
endclass
`endif
```

Responder sequencer (piece 1): `mon_req_fifo` (not `req_fifo`: rule 17), flushed on reset;
`rst_count` lets the response sequence mark responses to pre-reset requests as stale.

<!-- uvc:slave xx_slave_sequencer.sv -->
```systemverilog
`ifndef XX_SLAVE_SEQUENCER_SV
`define XX_SLAVE_SEQUENCER_SV
// Responder sequencer: the monitor's req_analysis_port feeds mon_req_fifo,
// which the response sequence reads. Not "req_fifo": children of a UVM base
// class must not reuse names UVM already uses.
class xx_slave_sequencer extends uvm_sequencer #(xx_item);
  `uvm_component_utils(xx_slave_sequencer)
  xx_slave_cfg                     cfg;
  uvm_analysis_export   #(xx_item) mon_req_export;
  uvm_tlm_analysis_fifo #(xx_item) mon_req_fifo;
  int unsigned                     rst_count;   // resets seen; responses for older requests are stale

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg            = xx_slave_cfg::get_cfg(this);
    mon_req_export = new("mon_req_export", this);
    mon_req_fifo   = new("mon_req_fifo", this);
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    mon_req_export.connect(mon_req_fifo.analysis_export);
  endfunction

  // Requests seen before a reset never get a response: flush on assertion,
  // and again on release for anything sampled on the reset edge.
  virtual task run_phase(uvm_phase phase);
    forever begin
      wait (cfg.vif.rst_n !== 1'b1);
      rst_count++;
      mon_req_fifo.flush();
      wait (cfg.vif.rst_n === 1'b1);
      mon_req_fifo.flush();
    end
  endtask
endclass
`endif
```

Response sequence (piece 1): bounded wait for a request (`idle_timeout_cycles`, counted only
out of reset); `uvm_fatal` on randomize failure; `build_response()` is the hook for a memory
or reference model.

<!-- uvc:slave xx_slave_rsp_seq.sv -->
```systemverilog
`ifndef XX_SLAVE_RSP_SEQ_SV
`define XX_SLAVE_RSP_SEQ_SV
// Forever responder: one response per observed request. The slave agent starts
// it; it ends with the run phase. No objections.
class xx_slave_rsp_seq extends uvm_sequence #(xx_item);
  `uvm_object_utils(xx_slave_rsp_seq)
  `uvm_declare_p_sequencer(xx_slave_sequencer)

  function new(string name = "xx_slave_rsp_seq");
    super.new(name);
  endfunction

  virtual task body();
    xx_item      rq;
    xx_item      rsp;
    int unsigned epoch;
    int unsigned max_d;
    forever begin
      wait_request(rq);
      epoch = p_sequencer.rst_count;
      max_d = p_sequencer.cfg.max_rsp_delay;
      rsp   = xx_item::type_id::create("rsp");
      start_item(rsp);
      if (!rsp.randomize() with { delay <= local::max_d; })
        `uvm_fatal("RAND", "response randomize failed")
      build_response(rq, rsp);
      rsp.aborted = (epoch != p_sequencer.rst_count);  // reset while waiting for grant: stale
      finish_item(rsp);
    end
  endtask

  // Response contents: echo here; a memory or reference model goes here.
  virtual function void build_response(xx_item rq, xx_item rsp);
    rsp.data = rq.data;
  endfunction

  // Bounded wait: polls the fifo once per cycle; idle cycles out of reset
  // beyond cfg.idle_timeout_cycles end the test instead of hanging it.
  task wait_request(output xx_item rq);
    int unsigned idle;
    while (!p_sequencer.mon_req_fifo.try_get(rq)) begin
      @(p_sequencer.cfg.vif.slv_cb);
      if (p_sequencer.cfg.vif.rst_n === 1'b1)
        idle++;
      else
        idle = 0;
      if (idle > p_sequencer.cfg.idle_timeout_cycles)
        `uvm_fatal("TMO", $sformatf("no request for %0d cycles", idle))
    end
  endtask
endclass
`endif
```

<!-- uvc:slave xx_slave_driver.sv -->
```systemverilog
`ifndef XX_SLAVE_DRIVER_SV
`define XX_SLAVE_DRIVER_SV
// Drives rsp_vld/rsp_data per response item. req_rdy belongs to xx_slave_bp_gen.
class xx_slave_driver extends xx_driver_base;
  `uvm_component_utils(xx_slave_driver)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task drive_idle();
    cfg.vif.rsp_vld  <= 1'b0;
    cfg.vif.rsp_data <= '0;
  endtask

  virtual task drive_item(xx_item t);
    int unsigned n;
    repeat (t.delay)
      @(cfg.vif.slv_cb);
    cfg.vif.rsp_vld  <= 1'b1;
    cfg.vif.rsp_data <= t.data;
    do begin
      @(cfg.vif.slv_cb);
      n++;
      if (n > cfg.max_wait_cycles)
        `uvm_fatal("TMO", $sformatf("rsp_rdy low for %0d cycles: %s", n, t.convert2string()))
    end while (!cfg.vif.slv_cb.rsp_rdy);
    cfg.vif.rsp_vld <= 1'b0;
  endtask
endclass
`endif
```

Back-pressure generator (piece 5): drives `req_rdy`. The outstanding count is maintained from
the sampled handshakes and cleared on reset; the stall at `max_outstanding` gives up after
`max_wait_cycles` (a loop that waits on a counter nobody updates is the classic hang).

<!-- uvc:slave xx_slave_bp_gen.sv -->
```systemverilog
`ifndef XX_SLAVE_BP_GEN_SV
`define XX_SLAVE_BP_GEN_SV
// Drives req_rdy from cfg.bp: alternating on/off stretches drawn from the
// profile, never more than cfg.max_outstanding requests without a response.
// The outstanding count is kept from the sampled handshakes (+1 per accepted
// request, -1 per accepted response), cleared on reset; a stall at the limit
// is bounded by cfg.max_wait_cycles.
class xx_slave_bp_gen extends uvm_component;
  `uvm_component_utils(xx_slave_bp_gen)
  xx_slave_cfg cfg;
  int unsigned outstanding;              // requests accepted, response not yet accepted
  int unsigned n_in_phase;               // requests accepted in the current profile phase
  int unsigned n_stall;                  // consecutive cycles held at max_outstanding

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg = xx_slave_cfg::get_cfg(this);
    if (cfg.max_outstanding == 0)
      `uvm_fatal("CFG", "max_outstanding must be >= 1")
  endfunction

  virtual task run_phase(uvm_phase phase);
    cfg.vif.req_rdy <= 1'b0;
    forever begin
      wait (cfg.vif.rst_n === 1'b1);
      fork
        begin : guard
          fork
            ready_loop();
            wait (cfg.vif.rst_n !== 1'b1);
          join_any
          disable fork;
        end
      join
      cfg.vif.req_rdy <= 1'b0;
      outstanding = 0;
      n_in_phase  = 0;
      n_stall     = 0;
    end
  endtask

  function void new_phase();
    if (!cfg.bp.randomize())
      `uvm_fatal("RAND", "back-pressure profile randomize failed")
    n_in_phase = 0;
    `uvm_info("BP", $sformatf("new phase: %s", cfg.bp.convert2string()), UVM_MEDIUM)
  endfunction

  function void count_handshakes();
    if (cfg.vif.slv_cb.req_vld && cfg.vif.slv_cb.req_rdy) begin
      outstanding++;
      n_in_phase++;
    end
    if (cfg.vif.slv_cb.rsp_vld && cfg.vif.slv_cb.rsp_rdy) begin
      if (outstanding == 0)
        `uvm_error("BP", "response accepted with no request outstanding")
      else
        outstanding--;
    end
  endfunction

  function int unsigned stretch(bit on);
    if (on)
      return cfg.bp.on_dly.next();
    return cfg.bp.off_dly.next();
  endfunction

  task ready_loop();
    bit          on;
    int unsigned left;                   // cycles left at the current level
    new_phase();
    on   = 1'b1;
    left = stretch(on);
    forever begin
      @(cfg.vif.slv_cb);
      count_handshakes();
      if (n_in_phase >= cfg.bp.items_per_phase)
        new_phase();
      if (outstanding >= cfg.max_outstanding) begin
        n_stall++;
        if (n_stall > cfg.max_wait_cycles)
          `uvm_fatal("TMO", $sformatf("%0d requests outstanding, no response for %0d cycles", outstanding, n_stall))
        cfg.vif.req_rdy <= 1'b0;
      end else begin
        n_stall = 0;
        if (left == 0) begin             // stretch over: switch level, skip an empty one
          on   = !on;
          left = stretch(on);
          if (left == 0) begin
            on   = !on;
            left = stretch(on);
          end
        end
        cfg.vif.req_rdy <= on;
        if (left > 0)
          left--;
      end
    end
  endtask
endclass
`endif
```

<!-- uvc:slave xx_slave_agent.sv -->
```systemverilog
`ifndef XX_SLAVE_AGENT_SV
`define XX_SLAVE_AGENT_SV
// Responder: monitor.req_analysis_port -> sqr.mon_req_fifo -> xx_slave_rsp_seq
// (started here, forever) -> driver. Back-pressure on req_rdy from bp_gen.
class xx_slave_agent extends uvm_agent;
  `uvm_component_utils(xx_slave_agent)
  xx_slave_cfg       cfg;
  xx_monitor         mon;
  xx_slave_sequencer sqr;
  xx_slave_driver    drv;
  xx_slave_bp_gen    bp_gen;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg = xx_slave_cfg::get_cfg(this);
    uvm_config_db#(xx_cfg)::set(this, "*", "cfg", cfg);   // children get it the same way
    mon = xx_monitor::type_id::create("mon", this);
    if (cfg.is_active == UVM_ACTIVE) begin
      sqr    = xx_slave_sequencer::type_id::create("sqr", this);
      drv    = xx_slave_driver::type_id::create("drv", this);
      bp_gen = xx_slave_bp_gen::type_id::create("bp_gen", this);
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    if (cfg.is_active == UVM_ACTIVE) begin
      drv.seq_item_port.connect(sqr.seq_item_export);
      mon.req_analysis_port.connect(sqr.mon_req_export);
    end
  endfunction

  virtual task run_phase(uvm_phase phase);
    xx_slave_rsp_seq seq;
    if (cfg.is_active == UVM_ACTIVE) begin
      seq = xx_slave_rsp_seq::type_id::create("rsp_seq");
      seq.start(sqr);
    end
  endtask
endclass

// Role binding used by xx_env
typedef xx_slave_agent xx_agent;
typedef xx_slave_cfg   xx_agent_cfg;
`endif
```

## Virtual sequences and demo testbench (piece 4)

Two generated UVCs, `cpu` (master) and `mem` (slave), two lanes each, through a pass-through
DUT stub. The virtual sequencer holds handles only; the base vseq carries no objection (the
test owns it, rule 7); the reset vseq waits for the tb's reset with a bound; the main vseq
runs the reset vseq and then one master sequence per lane in parallel.
`+MID_RST_CYCLE=<n>` reasserts reset mid-traffic to exercise the reset paths.

```bash
python3 ~/.claude/skills/uvm-verification/scripts/new_uvc.py --name cpu --role master --out cpu
```
```bash
python3 ~/.claude/skills/uvm-verification/scripts/new_uvc.py --name mem --role slave --out mem
```

File `clk_rst_if.sv`:

```systemverilog
// Read-only clock/reset view for virtual sequences. The tb (or a clock/reset
// agent) drives rst_n; sequences only wait on it.
interface clk_rst_if (
  input logic clk,
  input logic rst_n
);
  clocking cb @(posedge clk);
    default input #1step;
    input rst_n;
  endclocking
endinterface
```

File `demo_bridge.sv`:

```systemverilog
// DUT stub: passes requests up -> dn and responses dn -> up.
module demo_bridge #(
  parameter int W = 32
) (
  input  logic         up_req_vld,
  output logic         up_req_rdy,
  input  logic [W-1:0] up_req_data,
  output logic         up_rsp_vld,
  input  logic         up_rsp_rdy,
  output logic [W-1:0] up_rsp_data,
  output logic         dn_req_vld,
  input  logic         dn_req_rdy,
  output logic [W-1:0] dn_req_data,
  input  logic         dn_rsp_vld,
  output logic         dn_rsp_rdy,
  input  logic [W-1:0] dn_rsp_data
);
  assign dn_req_vld  = up_req_vld;
  assign up_req_rdy  = dn_req_rdy;
  assign dn_req_data = up_req_data;
  assign up_rsp_vld  = dn_rsp_vld;
  assign dn_rsp_rdy  = up_rsp_rdy;
  assign up_rsp_data = dn_rsp_data;
endmodule
```

File `demo_pkg.sv`:

```systemverilog
// Virtual sequencer, base / reset / main virtual sequences, top env and test
// for a master UVC (cpu) and a slave UVC (mem) generated by new_uvc.py.
package demo_pkg;
  import uvm_pkg::*;
  import cpu_pkg::*;
  import mem_pkg::*;
  `include "uvm_macros.svh"

  // ---------------- virtual sequencer: handles only, no stimulus
  class demo_vsequencer extends uvm_sequencer;
    `uvm_component_utils(demo_vsequencer)
    virtual clk_rst_if  cr_vif;
    cpu_master_sequencer cpu_sqr[];      // filled by the env in connect_phase

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual clk_rst_if)::get(this, "", "cr_vif", cr_vif))
        `uvm_fatal("VIF", "cr_vif not set")
    endfunction
  endclass

  // ---------------- base virtual sequence: no objections, no delays, no pin writes
  class demo_base_vseq extends uvm_sequence;
    `uvm_object_utils(demo_base_vseq)
    `uvm_declare_p_sequencer(demo_vsequencer)

    function new(string name = "demo_base_vseq");
      super.new(name);
    endfunction

    task wait_cycles(int unsigned n);
      repeat (n)
        @(p_sequencer.cr_vif.cb);
    endtask
  endclass

  // ---------------- reset: the tb drives reset; this only waits for release and settles
  class demo_reset_vseq extends demo_base_vseq;
    `uvm_object_utils(demo_reset_vseq)
    rand int unsigned settle_cycles;
    int unsigned      max_rst_cycles = 1000;  // bound: reset that never releases ends the test
    constraint c_settle { soft settle_cycles inside {[2:8]}; }

    function new(string name = "demo_reset_vseq");
      super.new(name);
    endfunction

    virtual task body();
      int unsigned n;
      while (p_sequencer.cr_vif.cb.rst_n !== 1'b1) begin
        @(p_sequencer.cr_vif.cb);
        n++;
        if (n > max_rst_cycles)
          `uvm_fatal("TMO", $sformatf("reset still asserted after %0d cycles", n))
      end
      wait_cycles(settle_cycles);
    endtask
  endclass

  // ---------------- main: reset, then traffic on every master in parallel
  class demo_main_vseq extends demo_base_vseq;
    `uvm_object_utils(demo_main_vseq)
    rand int unsigned n_items;
    constraint c_n { soft n_items inside {[20:50]}; }

    function new(string name = "demo_main_vseq");
      super.new(name);
    endfunction

    virtual task body();
      demo_reset_vseq rst_seq;
      rst_seq = demo_reset_vseq::type_id::create("rst_seq");
      if (!rst_seq.randomize())
        `uvm_fatal("RAND", "reset vseq randomize failed")
      rst_seq.start(p_sequencer, this);
      foreach (p_sequencer.cpu_sqr[i]) begin
        fork
          automatic int unsigned j = i;
          run_master(j);
        join_none
      end
      wait fork;
    endtask

    task run_master(int unsigned j);
      cpu_master_rand_seq seq;
      seq = cpu_master_rand_seq::type_id::create($sformatf("cpu_seq%0d", j));
      if (!seq.randomize() with { n == local::n_items; })
        `uvm_fatal("RAND", "master seq randomize failed")
      seq.start(p_sequencer.cpu_sqr[j], this);
      `uvm_info("VSEQ", $sformatf("cpu%0d: %0d items, %0d aborted by reset", j, seq.n, seq.n_aborted), UVM_LOW)
    endtask
  endclass

  // ---------------- top env: one UVC per role, plus the virtual sequencer
  class demo_env extends uvm_env;
    `uvm_component_utils(demo_env)
    cpu_env         cpu;
    mem_env         mem;
    demo_vsequencer vsqr;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      cpu  = cpu_env::type_id::create("cpu", this);
      mem  = mem_env::type_id::create("mem", this);
      vsqr = demo_vsequencer::type_id::create("vsqr", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      vsqr.cpu_sqr = new[cpu.agent.size()];
      foreach (cpu.agent[i])
        vsqr.cpu_sqr[i] = cpu.agent[i].sqr;
    endfunction
  endclass

  // ---------------- test: owns the objection and the per-instance config
  class demo_test extends uvm_test;
    `uvm_component_utils(demo_test)
    demo_env    env;
    cpu_env_cfg cpu_cfg;
    mem_env_cfg mem_cfg;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      uvm_root::get().set_timeout(1ms, 1);     // hang guard; size from the longest test
      cpu_cfg            = cpu_env_cfg::type_id::create("cpu_cfg");
      cpu_cfg.num_agents = 2;
      cpu_cfg.build_instances();
      mem_cfg            = mem_env_cfg::type_id::create("mem_cfg");
      mem_cfg.num_agents = 2;
      mem_cfg.build_instances();
      mem_cfg.agent_cfg[1].bp.w_b2b    = 0;   // per-instance tuning: lane 1 always back-pressures
      mem_cfg.agent_cfg[1].max_rsp_delay = 2;
      uvm_config_db#(cpu_env_cfg)::set(this, "env.cpu", "cfg", cpu_cfg);
      uvm_config_db#(mem_env_cfg)::set(this, "env.mem", "cfg", mem_cfg);
      env = demo_env::type_id::create("env", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
      demo_main_vseq vseq;
      vseq = demo_main_vseq::type_id::create("vseq");
      phase.raise_objection(this);
      if (!vseq.randomize())
        `uvm_fatal("RAND", "main vseq randomize failed")
      vseq.start(env.vsqr);
      phase.phase_done.set_drain_time(this, 200ns);
      phase.drop_objection(this);
    endtask
  endclass
endpackage
```

File `tb_top.sv`:

```systemverilog
module tb_top;
  import uvm_pkg::*;
  import demo_pkg::*;

  localparam int N = 2;                  // lanes: cpu master i <-> bridge i <-> mem slave i

  logic clk = 1'b0;                      // TB-only initializers
  logic rst_n = 1'b0;
  always #5ns clk = ~clk;

  // Reset is driven here (or by a clock/reset agent), never by a sequence.
  // +MID_RST_CYCLE=<n> asserts it again n cycles after release (reset in flight).
  initial begin : reset_gen
    int unsigned mid_rst_cycle;
    repeat (5)
      @(posedge clk);
    rst_n <= 1'b1;
    if ($value$plusargs("MID_RST_CYCLE=%d", mid_rst_cycle)) begin
      repeat (mid_rst_cycle)
        @(posedge clk);
      rst_n <= 1'b0;
      repeat (5)
        @(posedge clk);
      rst_n <= 1'b1;
    end
  end

  clk_rst_if cr_if (clk, rst_n);

  for (genvar g = 0; g < N; g++) begin : g_lane
    cpu_if cpu_vif (clk, rst_n);
    mem_if mem_vif (clk, rst_n);

    demo_bridge u_dut (
      .up_req_vld (cpu_vif.req_vld),  .up_req_rdy (cpu_vif.req_rdy),  .up_req_data(cpu_vif.req_data),
      .up_rsp_vld (cpu_vif.rsp_vld),  .up_rsp_rdy (cpu_vif.rsp_rdy),  .up_rsp_data(cpu_vif.rsp_data),
      .dn_req_vld (mem_vif.req_vld),  .dn_req_rdy (mem_vif.req_rdy),  .dn_req_data(mem_vif.req_data),
      .dn_rsp_vld (mem_vif.rsp_vld),  .dn_rsp_rdy (mem_vif.rsp_rdy),  .dn_rsp_data(mem_vif.rsp_data)
    );

    // One key per instance, as the UVC env expects: <name>_vif<i>
    initial begin
      uvm_config_db#(virtual cpu_if)::set(null, "uvm_test_top.env.cpu", $sformatf("cpu_vif%0d", g), cpu_vif);
      uvm_config_db#(virtual mem_if)::set(null, "uvm_test_top.env.mem", $sformatf("mem_vif%0d", g), mem_vif);
    end
  end

  // Waves on demand (+WAVES): FSDB with +define+FSDB (VCS), VCD otherwise.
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
    uvm_config_db#(virtual clk_rst_if)::set(null, "uvm_test_top.env.vsqr", "cr_vif", cr_if);
    run_test();
  end
endmodule
```

File `demo.f`:

```text
-F cpu/cpu.f
-F mem/mem.f
clk_rst_if.sv
demo_bridge.sv
demo_pkg.sv
tb_top.sv
```

Elaborate (from the demo directory), then run on a UVM simulator (`templates.md` § Run commands):

```bash
python3 ~/.claude/skills/hw-flow/scripts/slang_check.py --exclude $UVM_HOME/src -- -I $UVM_HOME/src -DUVM_NO_DPI $UVM_HOME/src/uvm_pkg.sv -f demo.f --top tb_top
```
```bash
./simv +UVM_TESTNAME=demo_test +ntb_random_seed=1 +MID_RST_CYCLE=40
```
