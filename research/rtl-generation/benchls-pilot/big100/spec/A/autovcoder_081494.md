# autovcoder_081494

The module autovcoder_081494 is a degenerate register file. Parameters: DW is 1, AW is 0, RST_VECTOR is a single 0 bit and NUM_WRITE is 0. Because of these values the write ports have the reversed range minus 1 down to 0, which makes each of them 2 bits wide. Ports: CLK (input, 1 bit), RST (input, 1 bit), WE (input, 2 bits), WADDR (input, 2 bits), WDATA (input, 2 bits) and DO (output, 1 bit).

There is exactly one storage bit, which drives DO directly. With zero write ports, no write ever occurs, so WE, WADDR and WDATA are ignored. Reset is synchronous and active low: on a rising edge of CLK, if RST is 0 the bit is set to 0 (the RST_VECTOR value); if RST is 1 the bit keeps its value. There is no initial value.
