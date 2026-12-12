The module vga_fifo is an 8-entry FIFO with parameters aw 3 and dw 8. Inputs: clk, aclr (active-low asynchronous clear), sclr (active-high synchronous clear), wreq, rreq (1 bit each), d (8 bits). Outputs: q (8 bits), nword (4-bit register), empty and full (1-bit registers), aempty and afull (1-bit combinational). No overflow or underflow protection: a write occurs whenever wreq is 1 and a read whenever rreq is 1.

Read and write pointers are 3-bit linear feedback shift registers. The successor of pointer p is p shifted left by one (old bit 2 dropped) with the new bit 0 equal to the XNOR of p's bits 2 and 1. From 0 the sequence is 0, 1, 3, 6, 5, 2, 4, then 0 again; 7 maps to itself. Both pointers advance to their successor on each clock when their request is 1.

The memory has eight 8-bit words, not reset. When wreq is 1, d is written at the write pointer on the clock edge. q is combinationally the word at the read pointer.

aempty is 1 when rreq is 1, wreq is 0 and the read pointer's successor equals the write pointer. afull is 1 when wreq is 1, rreq is 0 and the write pointer's successor equals the read pointer.

Each clock, empty becomes aempty OR (empty AND (wreq equals rreq)); full becomes afull OR (full AND (wreq equals rreq)). The source computes these with a 1-bit sum that equals this XNOR, so e.g. a read without write clears a set empty flag. nword increments (mod 16) when wreq is 1 and rreq is 0, decrements when rreq is 1 and wreq is 0, else holds.

aclr low asynchronously, or sclr high at a clock edge, sets both pointers and nword to 0, empty to 1 and full to 0; aclr has priority.
