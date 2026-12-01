# Functional coverage and SVA

## Coverage model design

Coverage measures **what the plan says matters**, not what is easy to sample.
Each covergroup / coverpoint carries the vplan ID in a comment or `option.comment`.

```systemverilog
covergroup cg_xfer with function sample(xfer_item t, bit backpressured);
  option.per_instance = 1;
  option.comment      = "VP-DMA-010..014";

  cp_len:   coverpoint t.len   { bins one = {1}; bins small = {[2:15]};
                                 bins max = {255}; bins other = default; }
  cp_burst: coverpoint t.burst { bins types[] = {FIXED, INCR, WRAP};
                                 illegal_bins rsvd = {RESERVED}; }
  cp_bp:    coverpoint backpressured;
  cp_align: coverpoint t.addr[2:0] { bins aligned = {0}; bins unaligned = {[1:7]}; }

  x_burst_len: cross cp_burst, cp_len {
    ignore_bins wrap_illegal = binsof(cp_burst) intersect {WRAP} &&
                               !binsof(cp_len.small);   // WRAP only 2,4,8,16
  }
  x_bp_burst: cross cp_bp, cp_burst;
endgroup
```

Checklist:
- Boundaries: 0, 1, max, max-1, wrap points, full/empty, almost-full.
- Every FSM state and legal transition (code coverage FSM + explicit transition bins for the important arcs).
- Concurrency: simultaneous events across interfaces (cross of per-interface activity).
- Error and recovery paths, reset during activity.
- Use `illegal_bins` only for things that are spec-illegal (it raises an error); otherwise `ignore_bins`.
- Avoid huge auto-generated crosses; each cross bin should mean something.

## SVA patterns

Put interface rules in the interface or a bind module. Use `disable iff (!rst_n)`.

```systemverilog
// valid/ready: stability while stalled
a_vr_stable: assert property (@(posedge clk) disable iff (!rst_n)
  valid && !ready |=> valid && $stable(data));

// No X on control after reset
a_no_x_ctl: assert property (@(posedge clk) disable iff (!rst_n)
  !$isunknown({valid, ready}));

// Request eventually acknowledged (bounded liveness for sim; unbounded for formal)
a_req_ack: assert property (@(posedge clk) disable iff (!rst_n)
  req |-> ##[1:16] ack);

// One-hot grant
a_onehot: assert property (@(posedge clk) disable iff (!rst_n) $onehot0(gnt));

// FIFO never overflows / underflows
a_no_ovf: assert property (@(posedge clk) disable iff (!rst_n) !(wr_en && full));
a_no_udf: assert property (@(posedge clk) disable iff (!rst_n) !(rd_en && empty));

// Cover: important scenarios actually happened
c_full_then_drain: cover property (@(posedge clk) full ##[1:$] empty);
c_bp_burst:        cover property (@(posedge clk) (valid && !ready)[*4] ##1 (valid && ready));
```

## Bind file (keeps RTL clean)

```systemverilog
module fifo_sva #(
  parameter AW = 4
) (
  input logic clk,
  input logic rst_n,
  input logic wr_en,
  input logic rd_en,
  input logic full,
  input logic empty
);
  a_no_ovf: assert property (@(posedge clk) disable iff (!rst_n) !(wr_en && full));
  a_no_udf: assert property (@(posedge clk) disable iff (!rst_n) !(rd_en && empty));
endmodule

bind sync_fifo fifo_sva #(.AW(AW)) u_sva (.*);
```

## Assume vs assert in formal

- On DUT **inputs**, the same property is an `assume` in formal (constrains the
  environment) and an `assert` when the block is integrated.
  Use a parameter or `` `ifdef FORMAL `` to switch.
- Every `assume` must be justified by the spec — an over-constrained environment
  proves nothing.
- Always add `cover` properties in formal to prove the environment is not vacuous.

Open-source Yosys supports only part of SVA and `bind`. With SymbiYosys, put
simple immediate/concurrent assertions inside the module under
`` `ifdef FORMAL `` and keep sequences simple (or use the Verific front end).

SymbiYosys minimal `.sby`:

```
[options]
mode prove
depth 20

[engines]
smtbmc

[script]
read -formal -D FORMAL sync_fifo.sv fifo_sva.sv
prep -top sync_fifo

[files]
sync_fifo.sv
fifo_sva.sv
```
