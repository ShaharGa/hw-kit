# CDC and reset reference

## Choosing a crossing scheme

| What crosses | Scheme | Notes |
|---|---|---|
| Quasi-static config bit | 2-flop sync | Source must be a flop output, no glitches |
| Single-bit level / status | 2-flop sync | 3-flop at high frequency or per foundry MTBF guidance |
| Single pulse event | Toggle + 2-flop + edge detect | Min spacing between pulses ≈ 3 dst clocks |
| Counter / pointer | Gray code + 2-flop per bit | Must change by exactly 1 per src clock |
| Multi-bit data, low rate | req/ack (4-phase) handshake with data held stable | Data bus is not synchronized — the qualifier is |
| Multi-bit data, streaming | Async FIFO | Gray pointers, depth sized for burst + sync latency |
| Quasi-static multi-bit config | Load-enable qualified by a synced strobe | Document "changed only when block idle" |

## Rules

1. One clock per `always_ff`. No logic on clock paths — instantiate a clock-gate cell wrapper (`ckgate`), never `assign gclk = clk & en`.
2. No combinational logic between the source flop and the first synchronizer flop.
3. No reconvergence: two independently synchronized signals must never be combined
   and assumed coherent in the destination domain.
4. Every synchronizer is a named module (`sync_*`) so the CDC tool and reviewer
   can identify it; never inline the two flops.
5. Constrain crossings: `set_max_delay -datapath_only` (or
   `set_false_path` only for truly static signals). Never leave them unconstrained.
6. Run structural CDC (Questa CDC, SpyGlass CDC, Meridian, or Vivado
   `report_cdc`) and resolve every violation or waive it with a reason.

## Reset strategy

- Default: active-low, **asynchronous assert, synchronous deassert**; follow the
  project's convention if it differs. Reset control state (valids, FSM state,
  counters); do not reset wide datapath flops unless required.
  One reset synchronizer per clock domain at the block or subsystem top:

```systemverilog
module rst_sync #(
  parameter STAGES = 2                            // synchronizer depth
) (
  input  logic clk,
  input  logic rst_async_n,
  output logic rst_sync_n
);

  // ---- 1. Signals
(* ASYNC_REG = "TRUE" *) logic [STAGES-1:0] q; // stages of one signal

  // ---- 2. Combinational logic
  assign rst_sync_n = q[STAGES-1];

  // ---- 3. Sequential logic
  always_ff @(posedge clk or negedge rst_async_n) begin
    if (~rst_async_n) begin
      q <= '0;
    end else begin
      q <= {q[STAGES-2:0], 1'b1};                 // shift in the deasserted level
    end
  end

endmodule
```

- FPGA (Xilinx/AMD): synchronous reset maps better to DSP/BRAM; prefer it there
  and avoid resetting flops that feed BRAM/DSP.
- Reset domain crossings (RDC): a flop reset by domain A feeding one in domain B
  with a different reset can go metastable on A's reset assertion. Isolate or
  sequence resets; run RDC checks for multi-reset designs.
- Never use reset as data; never generate a reset from combinational logic
  without a synchronizer.

## Metastability MTBF quick sanity

MTBF = e^(t_r/τ) / (T_0 · f_clk · f_data). If the margin to the next flop is small
at high frequency, add a third flop. Use the library's τ/T_0 when available.
