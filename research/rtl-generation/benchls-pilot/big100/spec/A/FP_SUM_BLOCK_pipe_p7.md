# FP_SUM_BLOCK_pipe_p7

The module is named FP_SUM_BLOCK_pipe_p7 and has no parameters. It is a single bubble-collapsing valid/ready pipeline register carrying a 96-bit payload.

Ports: input nvdla_core_clk (1 bit), the clock; input nvdla_core_rstn (1 bit), an active-low asynchronous reset; input stage1_pipe_in_pd_d2 (96 bits), incoming payload; input stage1_pipe_in_vld_d2 (1 bit), incoming valid; output stage1_pipe_in_rdy_d2 (1 bit), ready back to the sender; output stage1_pipe_in_pd_d3 (96 bits), outgoing payload; output stage1_pipe_in_vld_d3 (1 bit), outgoing valid; input stage1_pipe_in_rdy_d3 (1 bit), ready from the receiver.

There are two state elements: a valid flag that resets to 0 asynchronously when nvdla_core_rstn is low, and a 96-bit data register that has no reset. Both update on the rising edge of nvdla_core_clk.

The accept signal is true when stage1_pipe_in_rdy_d3 is 1 or the valid flag is 0, and stage1_pipe_in_rdy_d2 is driven combinationally by this accept signal. On each clock edge when not in reset, the valid flag loads stage1_pipe_in_vld_d2 if accept is true, and otherwise is set to 1 (it stays 1 while the receiver stalls). The data register loads stage1_pipe_in_pd_d2 when accept is true and stage1_pipe_in_vld_d2 is 1; otherwise it holds its value.

The outputs stage1_pipe_in_vld_d3 and stage1_pipe_in_pd_d3 are the valid flag and the data register respectively.
