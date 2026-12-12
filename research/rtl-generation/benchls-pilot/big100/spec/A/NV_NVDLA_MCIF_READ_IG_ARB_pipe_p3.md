# NV_NVDLA_MCIF_READ_IG_ARB_pipe_p3

The module NV_NVDLA_MCIF_READ_IG_ARB_pipe_p3 is a valid/ready pipeline stage for a 75-bit payload, made of a bubble-collapsing pipe register followed by a skid buffer. It has no parameters. Inputs: nvdla_core_clk (clock), nvdla_core_rstn (active-low asynchronous reset), arb_src2_rdy (downstream ready, 1 bit), bpt2arb_req2_pd (75-bit upstream payload) and bpt2arb_req2_valid (upstream valid, 1 bit). Outputs: arb_src2_pd (75-bit downstream payload), arb_src2_vld (downstream valid) and bpt2arb_req2_ready (upstream ready).

State: pipe_valid (1 bit), pipe_data (75 bits), pipe_ready (1 bit), skid_valid (1 bit), skid_ready_flop (1 bit) and skid_data (75 bits). On reset, pipe_valid and skid_valid become 0 while pipe_ready and skid_ready_flop become 1. The data registers pipe_data and skid_data are never reset and have no initial value. All registers update on the rising edge of nvdla_core_clk.

First stage. A combinational signal ready_bc is pipe_ready OR NOT pipe_valid, and bpt2arb_req2_ready equals ready_bc. On each clock edge, pipe_valid becomes bpt2arb_req2_valid if ready_bc is 1, otherwise it becomes (stays) 1. pipe_data is loaded with bpt2arb_req2_pd when ready_bc and bpt2arb_req2_valid are both 1, and otherwise holds.

Second stage (skid buffer). Combinationally, catch is pipe_valid AND skid_ready_flop AND NOT arb_src2_rdy. skid_ready is arb_src2_rdy when skid_valid is 1, and NOT catch when skid_valid is 0. On each clock edge out of reset: skid_valid becomes NOT arb_src2_rdy if skid_valid was 1, otherwise it becomes catch; skid_ready_flop becomes skid_ready; pipe_ready becomes skid_ready. skid_data is loaded with pipe_data when catch is 1 and otherwise holds.

Outputs. When skid_ready_flop is 1, arb_src2_vld equals pipe_valid and arb_src2_pd equals pipe_data; when skid_ready_flop is 0, arb_src2_vld equals skid_valid and arb_src2_pd equals skid_data. Both are combinational from the registers. Assertion code in the source is simulation-only and has no functional effect.
