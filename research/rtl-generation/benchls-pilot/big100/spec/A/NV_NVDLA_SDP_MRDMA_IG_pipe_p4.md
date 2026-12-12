# NV_NVDLA_SDP_MRDMA_IG_pipe_p4

The module is named NV_NVDLA_SDP_MRDMA_IG_pipe_p4 and has no parameters. It is a valid/ready pipeline element made of an input skid buffer followed by a bubble-collapsing pipeline register, carrying a 79-bit payload.

Ports: input nvdla_core_clk (1 bit), the clock; input nvdla_core_rstn (1 bit), an active-low asynchronous reset; input cv_int_rd_req_pd_d0 (79 bits), the incoming payload; input cv_int_rd_req_valid_d0 (1 bit), incoming valid; output cv_int_rd_req_ready_d0 (1 bit), ready back to the sender; output cv_int_rd_req_pd_d1 (79 bits), outgoing payload; output cv_int_rd_req_valid_d1 (1 bit), outgoing valid; input cv_int_rd_req_ready_d1 (1 bit), ready from the receiver. All state updates on the rising clock edge.

State elements: a skid-valid flag that resets to 0; a skid-ready flop that resets to 1; the cv_int_rd_req_ready_d0 output itself, which is a flop that resets to 1; a pipe-valid flag that resets to 0; and two 79-bit data registers, the skid data and the pipe data, which have no reset and simply hold their value unless loaded.

Combinational signals. The pipe-accept signal is true when cv_int_rd_req_ready_d1 is 1 or the pipe-valid flag is 0. The skid-catch signal is true when cv_int_rd_req_valid_d0 is 1, the skid-ready flop is 1 and pipe-accept is false. The next-ready signal equals pipe-accept when the skid-valid flag is 1, and otherwise equals the inverse of skid-catch. The intermediate valid equals cv_int_rd_req_valid_d0 when the skid-ready flop is 1, otherwise the skid-valid flag; the intermediate data equals cv_int_rd_req_pd_d0 when the skid-ready flop is 1, otherwise the skid data register.

Clocked behaviour when not in reset. The skid-valid flag becomes the inverse of pipe-accept if it is currently 1, and otherwise becomes skid-catch. The skid-ready flop and the cv_int_rd_req_ready_d0 output both load the next-ready signal (they always carry the same value). The skid data register loads cv_int_rd_req_pd_d0 when skid-catch is true, otherwise holds. The pipe-valid flag loads the intermediate valid when pipe-accept is true, and otherwise is set to 1 (it stays 1 while stalled). The pipe data register loads the intermediate data when pipe-accept is true and the intermediate valid is 1, and otherwise holds.

Outputs: cv_int_rd_req_valid_d1 equals the pipe-valid flag and cv_int_rd_req_pd_d1 equals the pipe data register, both directly from the registers. cv_int_rd_req_ready_d0 is the registered output described above.
