The module uart_tx has inputs clk, rst (synchronous, active high), baud_tick, en and an 8-bit ext_data_in, and a 1-bit output tx. A 2-bit state register (IDLE 0, START 1, DATA 2, STOP 3) is cleared by rst and otherwise loads the next state each rising clk edge.

A 4-bit counter c16 and a pulse flag p16 are cleared by rst. When baud_tick is 0, c16 holds and p16 is 0. When baud_tick is 1: in IDLE both clear; otherwise, if c16 is 15 it wraps to 0 and p16 is 1, else c16 increments and p16 is 0.

A 3-bit counter c8, a flag p8 and an 8-bit shift register d are cleared by rst. Outside DATA, c8 and p8 clear and d loads ext_data_in every cycle. In DATA, when baud_tick is 1 and c16 is 15: if c8 is 7, c8 wraps to 0, p8 is 1 and d holds; else c8 increments, p8 is 0 and d shifts left by one inserting 0. Otherwise in DATA, c8 and d hold and p8 is 0.

Next state: IDLE goes to START when en is 1; START goes to DATA when p16 is 1; DATA goes to STOP when p8 is 1; STOP goes to IDLE when p16 is 1; otherwise the state is kept. While rst is 1 the next state is IDLE.

tx is combinational: 1 in IDLE and STOP, 0 in START, d bit 7 in DATA. Quirk: tx is a latch that is not updated while rst is 1, so during reset it keeps the value it had just before rst rose (unknown at power up).
