# NV_NVDLA_MCIF_WRITE_IG_SPT_pipe_p1

The module is named NV_NVDLA_MCIF_WRITE_IG_SPT_pipe_p1 and has no parameters. It is a single bubble-collapsing valid/ready pipeline register carrying a 77-bit payload.

Ports: input nvdla_core_clk (1 bit), the clock; input nvdla_core_rstn (1 bit), an active-low asynchronous reset; input arb2spt_cmd_pd (77 bits), incoming payload; input arb2spt_cmd_valid (1 bit), incoming valid; output arb2spt_cmd_ready (1 bit), ready back to the sender; output spt_cmd_pd (77 bits), outgoing payload; output spt_cmd_vld (1 bit), outgoing valid; input spt_cmd_rdy (1 bit), ready from the receiver.

There are two state elements: a valid flag that resets to 0 asynchronously when nvdla_core_rstn is low, and a 77-bit data register that has no reset. Both update on the rising edge of nvdla_core_clk.

The accept signal is true when spt_cmd_rdy is 1 or the valid flag is 0, and arb2spt_cmd_ready is driven combinationally by this accept signal. On each clock edge when not in reset, the valid flag loads arb2spt_cmd_valid if accept is true, and otherwise is set to 1 (it stays 1 while the receiver stalls). The data register loads arb2spt_cmd_pd when accept is true and arb2spt_cmd_valid is 1; otherwise it holds its value.

The outputs spt_cmd_vld and spt_cmd_pd are the valid flag and the data register respectively.
