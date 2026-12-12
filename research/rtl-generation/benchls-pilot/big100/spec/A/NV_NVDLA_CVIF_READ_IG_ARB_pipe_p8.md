# NV_NVDLA_CVIF_READ_IG_ARB_pipe_p8

The module is named NV_NVDLA_CVIF_READ_IG_ARB_pipe_p8 and has no parameters. It is a valid/ready pipeline element made of a bubble-collapsing pipeline register followed by an output skid buffer, carrying a 75-bit payload.

Ports: input nvdla_core_clk (1 bit), the clock; input nvdla_core_rstn (1 bit), an active-low asynchronous reset; input bpt2arb_req7_pd (75 bits), the incoming payload; input bpt2arb_req7_valid (1 bit), incoming valid; output bpt2arb_req7_ready (1 bit), ready back to the sender; output arb_src7_pd (75 bits), outgoing payload; output arb_src7_vld (1 bit), outgoing valid; input arb_src7_rdy (1 bit), ready from the receiver. All state updates on the rising clock edge.

State elements: a pipe-valid flag that resets to 0; a pipe-ready flop that resets to 1; a skid-valid flag that resets to 0; a skid-ready flop that resets to 1; and two 75-bit data registers, the pipe data and the skid data, which have no reset and hold their value unless loaded.

Combinational signals. The pipe-accept signal is true when the pipe-ready flop is 1 or the pipe-valid flag is 0, and bpt2arb_req7_ready is driven directly by pipe-accept. The skid-catch signal is true when the pipe-valid flag is 1, the skid-ready flop is 1 and arb_src7_rdy is 0. The next-ready signal equals arb_src7_rdy when the skid-valid flag is 1, and otherwise equals the inverse of skid-catch.

Clocked behaviour when not in reset. The pipe-valid flag loads bpt2arb_req7_valid when pipe-accept is true, and otherwise is set to 1. The pipe data register loads bpt2arb_req7_pd when pipe-accept is true and bpt2arb_req7_valid is 1, otherwise holds. The skid-valid flag becomes the inverse of arb_src7_rdy if it is currently 1, and otherwise becomes skid-catch. Both the skid-ready flop and the pipe-ready flop load the next-ready signal (they always carry the same value). The skid data register loads the pipe data register's current value when skid-catch is true, otherwise holds.

Outputs, combinational: arb_src7_vld equals the pipe-valid flag when the skid-ready flop is 1, otherwise the skid-valid flag; arb_src7_pd equals the pipe data register when the skid-ready flop is 1, otherwise the skid data register.
