# NV_NVDLA_CVIF_READ_EG_pipe_p4

The module is named NV_NVDLA_CVIF_READ_EG_pipe_p4 and has no parameters. It is a valid/ready pipeline element made of an input skid buffer followed by a bubble-collapsing pipeline register, carrying a 514-bit payload.

Ports: input nvdla_core_clk (1 bit), the clock; input nvdla_core_rstn (1 bit), an active-low asynchronous reset; input dma2_pd (514 bits), the incoming payload; input dma2_vld (1 bit), incoming valid; output dma2_rdy (1 bit), ready back to the sender; output cvif2pdp_rd_rsp_pd (514 bits), outgoing payload; output cvif2pdp_rd_rsp_valid (1 bit), outgoing valid; input cvif2pdp_rd_rsp_ready (1 bit), ready from the receiver. All state updates on the rising clock edge.

State elements: a skid-valid flag that resets to 0; a skid-ready flop that resets to 1; the dma2_rdy output itself, which is a flop that resets to 1; a pipe-valid flag that resets to 0; and two 514-bit data registers, the skid data and the pipe data, which have no reset and simply hold their value unless loaded.

Combinational signals. The pipe-accept signal is true when cvif2pdp_rd_rsp_ready is 1 or the pipe-valid flag is 0. The skid-catch signal is true when dma2_vld is 1, the skid-ready flop is 1 and pipe-accept is false. The next-ready signal equals pipe-accept when the skid-valid flag is 1, and otherwise equals the inverse of skid-catch. The intermediate valid equals dma2_vld when the skid-ready flop is 1, otherwise the skid-valid flag; the intermediate data equals dma2_pd when the skid-ready flop is 1, otherwise the skid data register.

Clocked behaviour when not in reset. The skid-valid flag becomes the inverse of pipe-accept if it is currently 1, and otherwise becomes skid-catch. The skid-ready flop and the dma2_rdy output both load the next-ready signal (they always carry the same value). The skid data register loads dma2_pd when skid-catch is true, otherwise holds. The pipe-valid flag loads the intermediate valid when pipe-accept is true, and otherwise is set to 1 (it stays 1 while stalled). The pipe data register loads the intermediate data when pipe-accept is true and the intermediate valid is 1, and otherwise holds.

Outputs: cvif2pdp_rd_rsp_valid equals the pipe-valid flag and cvif2pdp_rd_rsp_pd equals the pipe data register, both directly from the registers. dma2_rdy is the registered output described above.
