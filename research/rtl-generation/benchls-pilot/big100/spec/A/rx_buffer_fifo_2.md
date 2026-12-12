The module rx_buffer_fifo_2 has parameter WIDTH equal to 400. Ports: inputs clk, arst (active-high asynchronous reset), din (WIDTH bits), din_valid, dout_wait (all 1 bit except din); outputs dout (WIDTH-bit register), dout_valid (1 bit) and overflow (1-bit register).

It is a two-entry buffer with two data slots A and B and 2-bit write and read pointers counting 0,1,2,3,0. Reset clears both slots, both pointers, dout, an internal flag content_valid, and overflow.

Writing: on each clock where din_valid is 1, din is stored in slot A if the write pointer's bit 0 is 0, else slot B, and the write pointer increments, always, even if full.

Full means the pointers' bit 1 differ and bit 0 are equal; empty means both bits are equal. A read happens in a cycle when the buffer is not empty and either content_valid is 0 or dout_wait is 0, and also whenever din_valid is 1 while full.

Each clock, content_valid becomes content_valid AND dout_wait; but on a read it becomes 1, dout is loaded from slot A when the read pointer's bit 0 is 0 and slot B otherwise, and the read pointer increments. Output dout_valid is content_valid AND NOT dout_wait. Overflow is registered each clock as din_valid AND full AND content_valid AND dout_wait, all using pre-edge values.
