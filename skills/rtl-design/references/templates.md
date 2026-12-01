# RTL templates

Vetted building blocks. Copy, rename, adapt — keep the structure.
All follow `coding-rules.md` and `declaration-rules.md`: fixed body order
(signals → combinational → always_ff → instances → assertions), one signal per
`always_ff`, conditional bodies on their own line, one declaration per line,
`logic` only, types in packages, assertions through `assert_defines.svh`.

## Assertion defines (`assert_defines.svh`)

SystemVerilog packages cannot hold `` `define `` macros (macros are
preprocessor-only), so the assertion "define package" is an include file. Put
it in a shared include dir (`+incdir+` in the filelist) and include it at the
top of every RTL file. All assertions in RTL go through these macros.

```systemverilog
// -----------------------------------------------------------------------------
// assert_defines.svh — assertion macros for RTL
// clk / rst_n default to the module's `clk` and `rst_n`; pass others explicitly:
//   `ASSERT(a_name, req |-> ##[1:4] ack)
//   `ASSERT(a_name, req |-> ##[1:4] ack, clk_core, rst_core_n)
// Under SYNTHESIS all dynamic assertions compile to nothing; ASSERT_STATIC stays
// (it is an elaboration-time check and must also stop synthesis).
// Failures report through ASSERT_FAIL: $error by default; with +define+ASSERT_UVM
// (UVM testbenches) through uvm_report_error, so the UVM pass/fail verdict counts them.
// -----------------------------------------------------------------------------
`ifndef ASSERT_DEFINES_SVH
`define ASSERT_DEFINES_SVH

// Elaboration-time parameter check (section 5 of every module)
`define ASSERT_STATIC(__name, __cond, __msg) \
  if (!(__cond)) begin : __name \
    $error("%s", __msg); \
  end

`ifdef SYNTHESIS

`define ASSERT(__name, __prop, __clk = clk, __rst_n = rst_n)
`define ASSERT_NEVER(__name, __prop, __clk = clk, __rst_n = rst_n)
`define ASSERT_KNOWN(__name, __sig, __clk = clk, __rst_n = rst_n)
`define ASSERT_ONEHOT0(__name, __sig, __clk = clk, __rst_n = rst_n)
`define ASSERT_VR_HOLD(__name, __valid, __ready, __data, __clk = clk, __rst_n = rst_n)
`define ASSUME(__name, __prop, __clk = clk, __rst_n = rst_n)
`define COVER(__name, __prop, __clk = clk, __rst_n = rst_n)

`else

`ifdef ASSERT_UVM
`define ASSERT_FAIL(__msg) uvm_pkg::uvm_report_error("ASSERT", $sformatf("%m: %s", __msg))
`else
`define ASSERT_FAIL(__msg) $error("%m: %s", __msg)
`endif

// Property must hold every cycle out of reset
`define ASSERT(__name, __prop, __clk = clk, __rst_n = rst_n) \
  __name: assert property (@(posedge __clk) disable iff (!__rst_n) (__prop)) \
    else `ASSERT_FAIL("assertion failed");

// Expression must never be true
`define ASSERT_NEVER(__name, __prop, __clk = clk, __rst_n = rst_n) \
  __name: assert property (@(posedge __clk) disable iff (!__rst_n) !(__prop)) \
    else `ASSERT_FAIL("forbidden condition occurred");

// No X/Z out of reset
`define ASSERT_KNOWN(__name, __sig, __clk = clk, __rst_n = rst_n) \
  __name: assert property (@(posedge __clk) disable iff (!__rst_n) !$isunknown(__sig)) \
    else `ASSERT_FAIL("signal is X/Z");

// At most one bit set
`define ASSERT_ONEHOT0(__name, __sig, __clk = clk, __rst_n = rst_n) \
  __name: assert property (@(posedge __clk) disable iff (!__rst_n) $onehot0(__sig)) \
    else `ASSERT_FAIL("more than one bit set");

// valid/ready: valid and data hold while stalled
`define ASSERT_VR_HOLD(__name, __valid, __ready, __data, __clk = clk, __rst_n = rst_n) \
  __name: assert property (@(posedge __clk) disable iff (!__rst_n) \
    (__valid) && !(__ready) |=> (__valid) && $stable(__data)) \
    else `ASSERT_FAIL("valid/data dropped before handshake");

// Environment constraint (formal); checked as an assertion in simulation
`define ASSUME(__name, __prop, __clk = clk, __rst_n = rst_n) \
  __name: assume property (@(posedge __clk) disable iff (!__rst_n) (__prop)) \
    else `ASSERT_FAIL("assumption violated");

// Scenario coverage
`define COVER(__name, __prop, __clk = clk, __rst_n = rst_n) \
  __name: cover property (@(posedge __clk) disable iff (!__rst_n) (__prop));

`endif  // SYNTHESIS

`endif  // ASSERT_DEFINES_SVH
```

## Module skeleton

```systemverilog
// -----------------------------------------------------------------------------
// <module_name>
// Purpose   : <one line>
// Latency   : <N> cycles in → out
// Throughput: 1 item / cycle
//
//   s_* ──► [stage0] ──► [stage1] ──► m_*
//              ▲ ready registered via skid buffer
// -----------------------------------------------------------------------------
`include "assert_defines.svh"

module module_name #(
  parameter DATA_W = 32,
  parameter DEPTH  = 16
) (
  input  logic              clk,
  input  logic              rst_n,
  // Slave stream
  input  logic              s_valid,
  output logic              s_ready,
  input  logic [DATA_W-1:0] s_data,
  // Master stream
  output logic              m_valid,
  input  logic              m_ready,
  output logic [DATA_W-1:0] m_data
);

  // ===========================================================================
  // 1. Signals — localparams and every signal declaration, one per line
  // ===========================================================================
localparam AW = $clog2(DEPTH);

logic [DATA_W-1:0] data_q;
logic valid_q;

  // ===========================================================================
  // 2. Combinational logic — assign and always_comb
  // ===========================================================================

  // ===========================================================================
  // 3. Sequential logic — always_ff, one signal per block
  // ===========================================================================

  // ===========================================================================
  // 4. Module instances
  // ===========================================================================

  // ===========================================================================
  // 5. Assertions — `ASSERT_STATIC parameter checks, then `ASSERT_* / `COVER
  // ===========================================================================
  `ASSERT_STATIC(g_depth_chk, DEPTH >= 2, "module_name: DEPTH must be >= 2")
  `ASSERT_VR_HOLD(a_m_hold, m_valid, m_ready, m_data)
  `ASSERT_KNOWN(a_m_valid_known, m_valid)

endmodule

```

## Package: enums, structs, typedefs

Every `typedef`, `enum`, and `struct` lives in `<blk>_pkg.sv`, never in a module.
A vector whose bits each mean something different is a packed struct.

```systemverilog
package ctrl_pkg;

  localparam STATE_W = 2;                          // FSM state encoding width

  typedef enum logic [STATE_W-1:0] {
    IDLE     = 0,
    REQ      = 1,
    WAIT_ACK = 2,
    DONE     = 3
  } state_e;

  // Not `logic [2:0] status` — each bit has its own meaning
  typedef struct packed {
    logic busy;
    logic done;
    logic err;
  } status_t;

endpackage
```

## FSM (two-process, registered outputs)

The module imports its package in the header, so its types and constants are
used without a prefix, in the port list too.

```systemverilog
`include "assert_defines.svh"

module ctrl_fsm
  import ctrl_pkg::*;
(
  input  logic    clk,
  input  logic    rst_n,
  input  logic    start,
  input  logic    ack,
  input  logic    cancel,
  output status_t status
);

  // ---- 1. Signals
state_e state_q;
state_e state_d;
state_e idle_next; // IDLE: start → REQ
state_e wait_next; // WAIT_ACK: cancel or ack → DONE
logic wait_exit; // WAIT_ACK ends: cancelled or acknowledged
status_t status_q;
status_t status_d;
status_t idle_status; // status update in IDLE
status_t wait_status; // status update in WAIT_ACK
status_t done_status; // status update in DONE

  // ---- 2. Combinational logic
  // Decision terms first, each a named signal
  assign wait_exit = cancel | ack;
  assign idle_next = start ? REQ : IDLE;
  assign wait_next = wait_exit ? DONE : WAIT_ACK;

  always_comb begin                     // start sets busy, clears done and err
    idle_status.busy = status_q.busy | start;
    idle_status.done = status_q.done & ~start;
    idle_status.err  = status_q.err & ~start;
  end

  always_comb begin                     // cancel sets err
    wait_status     = status_q;
    wait_status.err = status_q.err | cancel;
  end

  always_comb begin
    done_status      = status_q;
    done_status.busy = 1'b0;
    done_status.done = 1'b1;
  end

  // Next state: one case, every item a plain assignment
  always_comb begin
    case (state_q)
      IDLE: begin
        state_d = idle_next;
      end
      REQ: begin
        state_d = WAIT_ACK;
      end
      WAIT_ACK: begin
        state_d = wait_next;
      end
      DONE: begin
        state_d = IDLE;
      end
      default: begin                    // unreachable encodings → safe state
        state_d = IDLE;
      end
    endcase
  end

  always_comb begin
    case (state_q)
      IDLE: begin
        status_d = idle_status;
      end
      REQ: begin
        status_d = status_q;
      end
      WAIT_ACK: begin
        status_d = wait_status;
      end
      DONE: begin
        status_d = done_status;
      end
      default: begin
        status_d = '0;
      end
    endcase
  end

  assign status = status_q;

  // ---- 3. Sequential logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      state_q <= IDLE;
    end else begin
      state_q <= state_d;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      status_q <= '0;
    end else begin
      status_q <= status_d;
    end
  end

  // ---- 4. Module instances: none

  // ---- 5. Assertions
  `ASSERT_NEVER(a_busy_and_done, status_q.busy && status_q.done)
  `ASSERT_KNOWN(a_state_known, state_q)
  `COVER(c_cancel, state_q == WAIT_ACK && cancel)

endmodule

```

## Skid buffer (full-throughput register slice, registered `s_ready`)

```systemverilog
`include "assert_defines.svh"

module rv_skid #(
  parameter W = 32
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         s_valid,
  output logic         s_ready,
  input  logic [W-1:0] s_data,
  output logic         m_valid,
  input  logic         m_ready,
  output logic [W-1:0] m_data
);

  // ---- 1. Signals
logic [W-1:0] data_q;
logic [W-1:0] skid_q;
logic valid_q;
logic skid_valid_q;
logic out_load; // output register may load
logic in_fire;
logic park; // input accepted while the output is stalled
logic skid_keep; // skid holds or is being filled
logic load_valid; // output valid when it loads
logic [W-1:0] load_data; // output data when it loads: skid first
logic valid_d;
logic skid_valid_d;
logic [W-1:0] data_d;
logic [W-1:0] skid_d;

  // ---- 2. Combinational logic
  assign out_load = m_ready | ~valid_q;
  assign in_fire  = s_valid & s_ready;
  assign s_ready  = ~skid_valid_q;                 // registered → breaks ready path
  assign m_valid  = valid_q;
  assign m_data   = data_q;
  assign park     = in_fire & ~out_load;

  // Next state: each register holds unless its load condition is true —
  // one source besides the hold value is a mux, not an always_comb with an if
  assign load_valid = skid_valid_q | s_valid;
  assign load_data  = skid_valid_q ? skid_q : s_data;
  assign valid_d    = out_load ? load_valid : valid_q;
  assign data_d     = out_load ? load_data : data_q;
  assign skid_d     = park ? s_data : skid_q;

  // skid holds data while the output is stalled; emptied when the output loads
  assign skid_keep    = skid_valid_q | in_fire;
  assign skid_valid_d = ~out_load & skid_keep;

  // ---- 3. Sequential logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      valid_q <= 1'b0;
    end else begin
      valid_q <= valid_d;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      skid_valid_q <= 1'b0;
    end else begin
      skid_valid_q <= skid_valid_d;
    end
  end

  always_ff @(posedge clk) begin                   // datapath: no reset
    data_q <= data_d;
  end

  always_ff @(posedge clk) begin                   // datapath: no reset
    skid_q <= skid_d;
  end

  // ---- 4. Module instances: none

  // ---- 5. Assertions
  `ASSERT_VR_HOLD(a_m_hold, m_valid, m_ready, m_data)
  `ASSERT_KNOWN(a_ctrl_known, {valid_q, skid_valid_q})

endmodule

```

## Synchronous FIFO (show-ahead, power-of-2 depth)

```systemverilog
`include "assert_defines.svh"

module sync_fifo #(
  parameter W     = 32,
  parameter DEPTH = 16
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         wr_en,
  input  logic [W-1:0] wr_data,
  output logic         full,
  input  logic         rd_en,
  output logic [W-1:0] rd_data,
  output logic         empty
);

  // ---- 1. Signals
localparam AW = $clog2(DEPTH);

logic [W-1:0] mem [DEPTH];
logic [AW:0] wptr_q; // extra MSB = wrap bit
logic [AW:0] rptr_q;
logic [AW-1:0] wr_addr; // memory address = wptr_q without the wrap bit
logic [AW-1:0] rd_addr; // memory address = rptr_q without the wrap bit
logic push; // write accepted
logic pop; // read accepted
logic wrap_diff; // pointers are on different laps
logic addr_eq; // pointers address the same entry
logic [AW:0] wptr_d;
logic [AW:0] rptr_d;

  // ---- 2. Combinational logic
  assign empty     = wptr_q == rptr_q;
  assign wrap_diff = wptr_q[AW] != rptr_q[AW];
  assign addr_eq   = wr_addr == rd_addr;
  assign full      = wrap_diff & addr_eq;
  assign wr_addr = wptr_q[AW-1:0];
  assign rd_addr = rptr_q[AW-1:0];
  assign rd_data = mem[rd_addr];
  assign push    = wr_en & ~full;
  assign pop     = rd_en & ~empty;
  assign wptr_d  = push ? wptr_q + 1'b1 : wptr_q;
  assign rptr_d  = pop ? rptr_q + 1'b1 : rptr_q;

  // ---- 3. Sequential logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      wptr_q <= '0;
    end else begin
      wptr_q <= wptr_d;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      rptr_q <= '0;
    end else begin
      rptr_q <= rptr_d;
    end
  end

  always_ff @(posedge clk) begin                   // RAM write template (kept for RAM inference)
    if (push) begin
      mem[wr_addr] <= wr_data;
    end
  end

  // ---- 4. Module instances: none

  // ---- 5. Assertions
  `ASSERT_STATIC(g_depth_chk, DEPTH == (1 << AW) && DEPTH >= 2, "sync_fifo: DEPTH must be a power of 2, >= 2")
  `ASSERT(a_full_push_ignored, wr_en && full |=> $stable(wptr_q))
  `ASSERT(a_empty_pop_ignored, rd_en && empty |=> $stable(rptr_q))
  `COVER(c_full, full)
  `COVER(c_push_when_full, wr_en && full)

endmodule

```

A push when full or pop when empty is ignored by design; the assertions check
that it really is. If your protocol forbids such requests instead, assert that
in the caller with `` `ASSERT_NEVER(a_no_overflow, wr_en && full) ``.

## 2-flop synchronizer (single-bit level)

```systemverilog
module sync_2ff #(
  parameter logic RST_VAL = 1'b0
) (
  input  logic clk_dst,
  input  logic rst_dst_n,
  input  logic d, // from another domain: flop output, glitch-free
  output logic q
);

  // ---- 1. Signals
(* ASYNC_REG = "TRUE" *) logic [1:0] sync_q; // stages of one signal; keep adjacent (FPGA)

  // ---- 2. Combinational logic
  assign q = sync_q[1];

  // ---- 3. Sequential logic
  always_ff @(posedge clk_dst or negedge rst_dst_n) begin
    if (~rst_dst_n) begin
      sync_q <= {2{RST_VAL}};
    end else begin
      sync_q <= {sync_q[0], d};
    end
  end

  // ---- 4. Module instances: none
  // ---- 5. Assertions: none

endmodule

```

On ASIC, replace the body with the library's synchronizer cell wrapper.

## Pulse synchronizer (toggle-based)

```systemverilog
module sync_pulse (
  input  logic clk_src,
  input  logic rst_src_n,
  input  logic pulse_src,
  input  logic clk_dst,
  input  logic rst_dst_n,
  output logic pulse_dst
);

  // ---- 1. Signals
logic tgl_q;
logic tgl_d;
logic tgl_sync;
logic tgl_sync_q;

  // ---- 2. Combinational logic
  assign pulse_dst = tgl_sync ^ tgl_sync_q;
  assign tgl_d     = pulse_src ? ~tgl_q : tgl_q;  // toggle once per source pulse

  // ---- 3. Sequential logic
  always_ff @(posedge clk_src or negedge rst_src_n) begin
    if (~rst_src_n) begin
      tgl_q <= 1'b0;
    end else begin
      tgl_q <= tgl_d;
    end
  end

  always_ff @(posedge clk_dst or negedge rst_dst_n) begin
    if (~rst_dst_n) begin
      tgl_sync_q <= 1'b0;
    end else begin
      tgl_sync_q <= tgl_sync;
    end
  end

  // ---- 4. Module instances
  sync_2ff u_sync (
    .clk_dst   (clk_dst),
    .rst_dst_n (rst_dst_n),
    .d         (tgl_q),
    .q         (tgl_sync)
  );

  // ---- 5. Assertions: none

endmodule

```

Constraint: source pulses must be spaced ≥ ~3 destination clocks apart.
Otherwise use a handshake or async FIFO.

## Asynchronous FIFO (gray pointers, Cummings style)

```systemverilog
`include "assert_defines.svh"

module async_fifo #(
  parameter W     = 32,
  parameter DEPTH = 16                // power of 2, >= 4
) (
  input  logic         wclk,
  input  logic         wrst_n,
  input  logic         winc,
  input  logic [W-1:0] wdata,
  output logic         wfull,
  input  logic         rclk,
  input  logic         rrst_n,
  input  logic         rinc,
  output logic [W-1:0] rdata,
  output logic         rempty
);

  // ---- 1. Signals
localparam AW = $clog2(DEPTH);

logic [W-1:0] mem [DEPTH];
// write domain
logic [AW:0] wbin;
logic [AW:0] wgray;
logic [AW:0] wbin_nx;
logic [AW:0] wgray_nx;
logic [AW:0] wq1_rgray; // rptr synchronizer stage 1
logic [AW:0] wq2_rgray; // rptr synchronizer stage 2
// read domain
logic [AW:0] rbin;
logic [AW:0] rgray;
logic [AW:0] rbin_nx;
logic [AW:0] rgray_nx;
logic [AW:0] rq1_wgray; // wptr synchronizer stage 1
logic [AW:0] rq2_wgray; // wptr synchronizer stage 2
logic [AW-1:0] wr_addr; // memory address = wbin without the wrap bit
logic [AW-1:0] rd_addr; // memory address = rbin without the wrap bit
logic wfull_d; // next write pointer meets the synchronized read pointer + one lap
logic rempty_d; // next read pointer meets the synchronized write pointer
logic wpush; // write accepted
logic rpop; // read accepted

  // ---- 2. Combinational logic
  assign wbin_nx  = wbin + {{AW{1'b0}}, wpush};           // write domain
  assign wgray_nx = {1'b0, wbin_nx[AW:1]} ^ wbin_nx;      // binary to Gray
  assign rbin_nx  = rbin + {{AW{1'b0}}, rpop};            // read domain
  assign rgray_nx = {1'b0, rbin_nx[AW:1]} ^ rbin_nx;      // binary to Gray

  assign wr_addr = wbin[AW-1:0];
  assign rd_addr = rbin[AW-1:0];
  assign rdata    = mem[rd_addr];
  assign wfull_d  = wgray_nx == {~wq2_rgray[AW:AW-1], wq2_rgray[AW-2:0]};
  assign rempty_d = rgray_nx == rq2_wgray;
  assign wpush    = winc & ~wfull;
  assign rpop     = rinc & ~rempty;

  // ---- 3. Sequential logic — write domain
  always_ff @(posedge wclk or negedge wrst_n) begin
    if (~wrst_n) begin
      wbin <= '0;
    end else begin
      wbin <= wbin_nx;
    end
  end

  always_ff @(posedge wclk or negedge wrst_n) begin
    if (~wrst_n) begin
      wgray <= '0;
    end else begin
      wgray <= wgray_nx;
    end
  end

  always_ff @(posedge wclk or negedge wrst_n) begin
    if (~wrst_n) begin
      wfull <= 1'b0;
    end else begin
      wfull <= wfull_d;
    end
  end

  always_ff @(posedge wclk) begin                  // RAM write template (kept for RAM inference)
    if (wpush) begin
      mem[wr_addr] <= wdata;
    end
  end

  always_ff @(posedge wclk or negedge wrst_n) begin   // rptr → wclk, stage 1
    if (~wrst_n) begin
      wq1_rgray <= '0;
    end else begin
      wq1_rgray <= rgray;
    end
  end

  always_ff @(posedge wclk or negedge wrst_n) begin   // rptr → wclk, stage 2
    if (~wrst_n) begin
      wq2_rgray <= '0;
    end else begin
      wq2_rgray <= wq1_rgray;
    end
  end

  // ---- 3. Sequential logic — read domain
  always_ff @(posedge rclk or negedge rrst_n) begin
    if (~rrst_n) begin
      rbin <= '0;
    end else begin
      rbin <= rbin_nx;
    end
  end

  always_ff @(posedge rclk or negedge rrst_n) begin
    if (~rrst_n) begin
      rgray <= '0;
    end else begin
      rgray <= rgray_nx;
    end
  end

  always_ff @(posedge rclk or negedge rrst_n) begin
    if (~rrst_n) begin
      rempty <= 1'b1;
    end else begin
      rempty <= rempty_d;
    end
  end

  always_ff @(posedge rclk or negedge rrst_n) begin   // wptr → rclk, stage 1
    if (~rrst_n) begin
      rq1_wgray <= '0;
    end else begin
      rq1_wgray <= wgray;
    end
  end

  always_ff @(posedge rclk or negedge rrst_n) begin   // wptr → rclk, stage 2
    if (~rrst_n) begin
      rq2_wgray <= '0;
    end else begin
      rq2_wgray <= rq1_wgray;
    end
  end

  // ---- 4. Module instances: none

  // ---- 5. Assertions
  `ASSERT_STATIC(g_depth_chk, DEPTH == (1 << AW) && DEPTH >= 4, "async_fifo: DEPTH must be a power of 2, >= 4")
  `ASSERT_KNOWN(a_wfull_known, wfull, wclk, wrst_n)
  `ASSERT_KNOWN(a_rempty_known, rempty, rclk, rrst_n)
  `ASSERT(a_wgray_one_step, $countones(wgray ^ $past(wgray)) <= 1, wclk, wrst_n)
  `ASSERT(a_rgray_one_step, $countones(rgray ^ $past(rgray)) <= 1, rclk, rrst_n)

endmodule

```

Notes: `full`/`empty` are pessimistic by design (they release 2–3 cycles late).
Constrain the gray pointer crossings with `set_max_delay -datapath_only` ≤ one
destination period (or the FPGA equivalent). The two `*_one_step` assertions
check the property the whole CDC scheme depends on: a gray pointer changes at
most one bit per clock.
