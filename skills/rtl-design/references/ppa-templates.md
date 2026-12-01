# PPA templates and coding for power, performance and area

The MAS §B.4 decision table (hw-spec-docs) decides pipeline depth, shared vs
replicated units, storage type and gating; these templates implement those
decisions. Read the decision table first, pick the template whose parameter the
table names, and never re-decide a PPA choice in RTL — a choice the table does
not make is a question for the architect.

All templates pass `rtl_style_check.py`, slang (`-Wextra -Wwidth-trunc
-Wwidth-expand`), Verilator `-Wall`, a self-checking simulation, and Yosys
`read_slang` synthesis with no latches.

## Coding rules that set PPA

1. **Enable-held registers, not clock gates, by default.** Write
   `x_d = load ? new : x_q` (the hold-mux rule). Commercial synthesis turns
   enable flops into clock gating (ICG insertion) automatically when gating is
   enabled; a hand-instantiated `ckgate` is only for block- or bank-level
   gating the MAS names.
2. **No reset on datapath registers.** Only control (valid, state, counters)
   is reset; data flops are smaller without the reset pin and are qualified by
   valid.
3. **Hold data on bubbles.** A data register loads only when its valid input
   is set, so idle pipelines don't toggle (`pipe`).
4. **Isolate expensive operands.** A multiplier, divider or wide adder gets
   operand registers that load only on a valid input (`op_iso_mul`), so its
   inputs stay still while idle.
5. **Logic depth is a budget.** The spec's per-stage level budget is checked
   with `timing_triage.py tier0 --budget N` after every RTL change; over budget
   means a MAS decision (more stages, different encoding), not a local hack.
6. **Write arithmetic as operators** (`a * b + c`), never as hand-built
   gates, so synthesis can choose and merge datapath implementations.
7. **Share or replicate by parameter.** One unit plus an arbiter
   (`shared_mul`) when the summed utilisation is below one operation per
   cycle; the decision table names the parameter.
8. **Storage type by parameter.** Same ports and latency for flops and SRAM
   (`store`), so the choice can change after synthesis results without
   touching the contract.
9. **Read registers load only on read enable** (`store_ff`), so read data
   does not toggle on idle cycles.

## Templates

| Template | Use for | Decision-table parameter |
|---|---|---|
| `ckgate` | Block- or bank-level clock gate (wrapper around the library ICG cell) | gating: clock gate |
| `op_iso_mul` | Operand isolation of an expensive datapath unit | gating: enable-held operands |
| `pipe` | Valid-qualified pipeline of configurable depth, no back-pressure | `STAGES` |
| `shared_mul` | One unit shared by N requesters, round-robin | `N` (and how many instances) |
| `store` + `store_ff` | 1W1R storage: flops or SRAM macro behind one parameter | `USE_SRAM` |

## `ckgate`

Replace `ICG_CELL` and its pins with the library's clock-gating cell (NanGate45: `CLKGATETST_X1`, pins `CK E SE GCK`). Under `SYNTHESIS` only the cell is built; the falling-edge model is for simulation.

```systemverilog
// -----------------------------------------------------------------------------
// ckgate
// Purpose   : Clock-gate wrapper. The only place logic touches a clock.
//             Synthesis: the library integrated clock-gating cell (ICG).
//             Simulation: an enable sampled on the falling edge, which equals
//             the ICG latch for an enable launched by rising-edge flops.
// Latency   : enable takes effect on the next rising edge
//
//   en ─┐
//       ├─OR─► [latch while clk low] ──AND── clk ──► gclk
//   test_en ┘
// -----------------------------------------------------------------------------
`include "assert_defines.svh"

module ckgate (
  input  logic clk,
  input  logic en,      // functional enable, launched on the rising edge
  input  logic test_en, // scan: clock always on in test mode
  output logic gclk
);

  // ---- 1. Signals
logic en_any; // functional or test enable
logic en_l_q; // enable held through the high phase

  // ---- 2. Combinational logic
  assign en_any = en | test_en;

`ifdef SYNTHESIS
  // ---- 3. Sequential logic: none (library cell)
  // ---- 4. Module instances
  // Replace ICG_CELL and its pin names with the library's clock-gating cell.
  ICG_CELL u_icg (
    .CK  (clk),
    .E   (en),
    .SE  (test_en),
    .GCK (gclk)
  );
`else
  assign gclk = clk & en_l_q;

  // ---- 3. Sequential logic
  always_ff @(negedge clk) begin
    en_l_q <= en_any;
  end

  // ---- 4. Module instances: none
`endif

  // ---- 5. Assertions: none

endmodule
```

## `op_iso_mul`

```systemverilog
// -----------------------------------------------------------------------------
// op_iso_mul
// Purpose   : Operand-isolated multiplier. Operand registers load only on a
//             valid input, so the multiplier inputs do not toggle while idle;
//             the product register loads only when its stage is valid.
// Parameters: W — operand width
// Latency   : 2 cycles in → out; throughput 1 / cycle; no back-pressure
//
//   in_a/in_b ─► [a_q,b_q: load on in_valid] ─► (*) ─► [p_q: load on vld1_q] ─► out_p
// -----------------------------------------------------------------------------
`include "assert_defines.svh"

module op_iso_mul #(
  parameter  W  = 16,
  localparam PW = 2 * W // product width
) (
  input  logic          clk,
  input  logic          rst_n,
  input  logic          in_valid,
  input  logic [W-1:0]  in_a,
  input  logic [W-1:0]  in_b,
  output logic          out_valid,
  output logic [PW-1:0] out_p
);

  // ---- 1. Signals
logic [W-1:0] a_q;
logic [W-1:0] b_q;
logic [W-1:0] a_d; // held while idle: no toggling into the multiplier
logic [W-1:0] b_d;
logic [PW-1:0] prod; // product of the held operands
logic [PW-1:0] p_q;
logic [PW-1:0] p_d;
logic vld1_q; // operand stage valid
logic vld2_q; // product stage valid

  // ---- 2. Combinational logic
  assign a_d       = in_valid ? in_a : a_q;
  assign b_d       = in_valid ? in_b : b_q;
  assign prod      = a_q * b_q;
  assign p_d       = vld1_q ? prod : p_q;
  assign out_valid = vld2_q;
  assign out_p     = p_q;

  // ---- 3. Sequential logic
  always_ff @(posedge clk) begin                   // datapath: no reset
    a_q <= a_d;
  end

  always_ff @(posedge clk) begin                   // datapath: no reset
    b_q <= b_d;
  end

  always_ff @(posedge clk) begin                   // datapath: no reset
    p_q <= p_d;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      vld1_q <= 1'b0;
    end else begin
      vld1_q <= in_valid;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      vld2_q <= 1'b0;
    end else begin
      vld2_q <= vld1_q;
    end
  end

  // ---- 4. Module instances: none

  // ---- 5. Assertions
  `ASSERT_KNOWN(a_vld_known, {vld1_q, vld2_q})

endmodule
```

## `pipe`

```systemverilog
// -----------------------------------------------------------------------------
// pipe
// Purpose   : Valid-qualified pipeline register chain. STAGES is the
//             MAS decision-table parameter for pipeline depth. Data registers
//             hold on bubbles (no reset, no toggling); only valid is reset.
//             No back-pressure: use an rv_skid chain when the consumer stalls.
// Parameters: W — data width; STAGES — register stages (>= 1)
// Latency   : STAGES cycles; throughput 1 / cycle
//
//   in ─► [stage 0] ─► [stage 1] ─► ... ─► [stage STAGES-1] ─► out
// -----------------------------------------------------------------------------
`include "assert_defines.svh"

module pipe #(
  parameter W      = 32,
  parameter STAGES = 2
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         in_valid,
  input  logic [W-1:0] in_data,
  output logic         out_valid,
  output logic [W-1:0] out_data
);

  // ---- 1. Signals
logic [STAGES-1:0] vld_q;
logic [STAGES-1:0] vld_d;
logic [STAGES-1:0][W-1:0] dat_q;
logic [STAGES-1:0][W-1:0] dat_d;
logic [STAGES:0] vld_c; // valid into each stage: input, then stage outputs
logic [STAGES:0][W-1:0] dat_c; // data into each stage

  // ---- 2. Combinational logic
  assign vld_c     = {vld_q, in_valid};
  assign dat_c     = {dat_q, in_data};
  assign vld_d     = vld_c[STAGES-1:0];
  assign out_valid = vld_q[STAGES-1];
  assign out_data  = dat_q[STAGES-1];

  // a stage loads only when valid data arrives: bubbles keep the old value
  always_comb begin
    dat_d = dat_q;
    for (int i = 0; i < STAGES; i++)
      dat_d[i] = vld_c[i] ? dat_c[i] : dat_q[i];
  end

  // ---- 3. Sequential logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      vld_q <= '0;
    end else begin
      vld_q <= vld_d;
    end
  end

  always_ff @(posedge clk) begin                   // datapath: no reset
    dat_q <= dat_d;
  end

  // ---- 4. Module instances: none

  // ---- 5. Assertions
  `ASSERT_STATIC(g_stages_chk, STAGES >= 1, "pipe: STAGES must be >= 1")
  `ASSERT_KNOWN(a_vld_known, vld_q)

endmodule
```

## `shared_mul`

```systemverilog
// -----------------------------------------------------------------------------
// shared_mul
// Purpose   : One multiplier shared by N requesters (area for throughput),
//             round-robin arbitration, result tagged with the requester id.
//             Use when the MAS decision table says the lanes' summed
//             utilisation is below one operation per cycle.
// Parameters: N — requesters (>= 2); W — operand width
// Latency   : 1 cycle grant → result; total throughput 1 / cycle;
//             each requester waits at most N-1 grants
//
//   req[0..N-1] ─► [round-robin: rotate by ptr, lowest set bit, rotate back]
//                      │ gnt (one-hot) ─► req_ready
//                      ▼
//   a/b[gidx] ─► (*) ─► [p_q, id_q, vld_q] ─► out_*
// -----------------------------------------------------------------------------
`include "assert_defines.svh"

module shared_mul #(
  parameter  N   = 4,
  parameter  W   = 16,
  localparam IDW = $clog2(N), // requester id width
  localparam PW  = 2 * W,     // product width
  localparam N2  = 2 * N      // doubled request vector for the rotation
) (
  input  logic                clk,
  input  logic                rst_n,
  input  logic [N-1:0]        req_valid,
  output logic [N-1:0]        req_ready,
  input  logic [N-1:0][W-1:0] req_a,
  input  logic [N-1:0][W-1:0] req_b,
  output logic                out_valid,
  output logic [IDW-1:0]      out_id,
  output logic [PW-1:0]       out_p
);

  // ---- 1. Signals
logic [N2-1:0] req2; // requests twice, so a right shift rotates
/* verilator lint_off UNUSEDSIGNAL */ // upper half is the rotation spill, unused by design
logic [N2-1:0] req2_sh;
/* verilator lint_on UNUSEDSIGNAL */
logic [N-1:0] req_rot; // requests rotated: ptr_q's requester at bit 0
logic [N-1:0] rot_m1;
logic [N-1:0] rot_low; // lowest set bit of the rotated requests
logic [N2-1:0] oh2;
logic [N-1:0] gnt; // one-hot grant, rotated back
logic any_req;
logic [IDW-1:0] gidx; // granted requester id
logic gidx_last; // granted the last requester: pointer wraps
logic [IDW-1:0] gidx_inc;
logic [IDW-1:0] ptr_next; // requester after the granted one
logic [IDW-1:0] ptr_q; // highest-priority requester
logic [IDW-1:0] ptr_d;
logic [W-1:0] sel_a;
logic [W-1:0] sel_b;
logic [PW-1:0] prod;
logic [PW-1:0] p_q;
logic [PW-1:0] p_d;
logic [IDW-1:0] id_q;
logic [IDW-1:0] id_d;
logic vld_q;

  // ---- 2. Combinational logic
  assign req2      = {req_valid, req_valid};
  assign req2_sh   = req2 >> ptr_q;
  assign req_rot   = req2_sh[N-1:0];
  assign rot_m1    = req_rot - 1'b1;
  assign rot_low   = req_rot & ~rot_m1;
  assign oh2       = {{N{1'b0}}, rot_low} << ptr_q;
  assign gnt       = oh2[N-1:0] | oh2[N2-1:N];
  assign any_req   = |req_valid;
  assign req_ready = gnt;

  // one-hot to index: gnt has at most one bit set
  always_comb begin
    gidx = '0;
    for (int i = 0; i < N; i++)
      gidx = gnt[i] ? IDW'(i) : gidx;
  end

  assign gidx_last = gidx == N - 1;
  assign gidx_inc  = gidx + 1'b1;
  assign ptr_next  = gidx_last ? '0 : gidx_inc;
  assign ptr_d     = any_req ? ptr_next : ptr_q;

  assign sel_a     = req_a[gidx];
  assign sel_b     = req_b[gidx];
  assign prod      = sel_a * sel_b;
  assign p_d       = any_req ? prod : p_q;
  assign id_d      = any_req ? gidx : id_q;
  assign out_valid = vld_q;
  assign out_id    = id_q;
  assign out_p     = p_q;

  // ---- 3. Sequential logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      ptr_q <= '0;
    end else begin
      ptr_q <= ptr_d;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
      vld_q <= 1'b0;
    end else begin
      vld_q <= any_req;
    end
  end

  always_ff @(posedge clk) begin                   // datapath: no reset
    p_q <= p_d;
  end

  always_ff @(posedge clk) begin                   // datapath: no reset
    id_q <= id_d;
  end

  // ---- 4. Module instances: none

  // ---- 5. Assertions
  `ASSERT_STATIC(g_n_chk, N >= 2, "shared_mul: N must be >= 2")
  `ASSERT_ONEHOT0(a_gnt_onehot0, gnt)
  `ASSERT(a_gnt_is_req, |gnt |-> |{gnt & req_valid})
  `ASSERT(a_grant_when_req, any_req |-> |gnt)

endmodule
```

## `store`

`sram_1r1w` is the project's wrapper around the memory-compiler macro, with the same ports and a 1-cycle read. Calibrate the flop/SRAM crossover per library and record it in the MAS.

```systemverilog
// -----------------------------------------------------------------------------
// store
// Purpose   : 1W1R storage whose implementation is a MAS decision-table
//             parameter: flop array or SRAM macro, same ports and the same
//             1-cycle read latency, so swapping never changes the contract.
//             Rule of thumb (calibrate per library): flops below ~1-2 Kbit,
//             SRAM macro above, unless the macro's minimum size is larger.
// Parameters: DEPTH, W, USE_SRAM (0 = flops, 1 = macro wrapper sram_1r1w)
// Latency   : read data 1 cycle after re; write takes effect next cycle
//
//   we/waddr/wdata ─┐
//                   ├─► USE_SRAM ? sram_1r1w : store_ff ─► rdata
//   re/raddr ───────┘
// -----------------------------------------------------------------------------
`include "assert_defines.svh"

module store #(
  parameter  DEPTH    = 64,
  parameter  W        = 32,
  parameter  USE_SRAM = 0,
  localparam AW       = $clog2(DEPTH)
) (
  input  logic          clk,
  input  logic          we,
  input  logic [AW-1:0] waddr,
  input  logic [W-1:0]  wdata,
  input  logic          re,
  input  logic [AW-1:0] raddr,
  output logic [W-1:0]  rdata
);

  // ---- 1. Signals: none
  // ---- 2. Combinational logic: none
  // ---- 3. Sequential logic: none

  // ---- 4. Module instances
  if (USE_SRAM) begin : g_sram
    // project wrapper around the memory-compiler macro (same ports)
    sram_1r1w #(.DEPTH(DEPTH), .W(W)) u_mem (
      .clk   (clk),
      .we    (we),
      .waddr (waddr),
      .wdata (wdata),
      .re    (re),
      .raddr (raddr),
      .rdata (rdata)
    );
  end else begin : g_ff
    store_ff #(.DEPTH(DEPTH), .W(W)) u_mem (
      .clk   (clk),
      .we    (we),
      .waddr (waddr),
      .wdata (wdata),
      .re    (re),
      .raddr (raddr),
      .rdata (rdata)
    );
  end

  // ---- 5. Assertions
  `ASSERT_STATIC(g_depth_chk, DEPTH >= 2, "store: DEPTH must be >= 2")

endmodule
```

## `store_ff`

```systemverilog
// -----------------------------------------------------------------------------
// store_ff
// Purpose   : Flop-array 1W1R storage for store. The read register loads only
//             on re, so rdata does not toggle on idle cycles.
// Parameters: DEPTH, W
// Latency   : read data 1 cycle after re
//
//   wdata ─► mem[waddr] ;  mem[raddr] ─► [rdata_q: load on re] ─► rdata
// -----------------------------------------------------------------------------
`include "assert_defines.svh"

module store_ff #(
  parameter  DEPTH = 64,
  parameter  W     = 32,
  localparam AW    = $clog2(DEPTH)
) (
  input  logic          clk,
  input  logic          we,
  input  logic [AW-1:0] waddr,
  input  logic [W-1:0]  wdata,
  input  logic          re,
  input  logic [AW-1:0] raddr,
  output logic [W-1:0]  rdata
);

  // ---- 1. Signals
logic [W-1:0] mem [DEPTH];
logic [W-1:0] rdata_q;

  // ---- 2. Combinational logic
  assign rdata = rdata_q;

  // ---- 3. Sequential logic (RAM template: write and read keep their enables)
  always_ff @(posedge clk) begin
    if (we)
      mem[waddr] <= wdata;
  end

  always_ff @(posedge clk) begin
    if (re)
      rdata_q <= mem[raddr];
  end

  // ---- 4. Module instances: none
  // ---- 5. Assertions: none

endmodule
```

