# uart_baud_rate

Module uart_baud_rate, no parameters. Inputs: clk, rst (active-high synchronous reset), en (1 bit each), baud_division (32 bits). Output: baud_tick, a 1-bit register. All registers change on the rising clk edge and reset to 0.

Two 1-bit registers delay en: the first loads en each cycle, the second loads the first, so the second is en from two cycles earlier.

A 32-bit counter and baud_tick update as follows when not in reset. If baud_division is 0, both become 0. Otherwise, if en is 1 and the two-cycle-delayed en is 0, the counter becomes 1 and baud_tick holds. Otherwise, if the counter equals baud_division, the counter becomes 0 and baud_tick 1. Otherwise the counter increments by 1 (wrapping) and baud_tick becomes 0.
