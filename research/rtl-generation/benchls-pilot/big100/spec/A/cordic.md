# cordic

The module cordic is a bit-serial CORDIC engine with parameter WIDTH equal to 16. Inputs, all 1 bit: clk, sclr (active-high synchronous clear), xi, yi, zi (serial operand bits) and rot (1 for rotation mode, 0 for vectoring). Outputs, all 1 bit: valid, xo, yo, zo. Everything updates on the rising edge of clk; when sclr is 1 every register listed below takes its clear value instead.

Control registers: a 4-bit round counter R (clear 0), a 4-bit bit counter B (clear 15), a sign-extend flag S (clear 0) and a last-round flag M (clear 0). Each non-clear cycle B decrements by 1, wrapping from 0 to 15. If B equals R, S is set to 1. If B is 0, then M loads (R equals 12), S is cleared to 0 (this wins over the set in the same cycle), and R becomes 0 if M is currently 1, else R plus 1. The output valid equals M, and M also acts as the input-select signal. The signal first is true when B equals 15.

Three 16-bit shift registers X, Y, Z (clear 0) shift right every non-clear cycle; their new bit 15 is, when M is 1, xi, yi, zi respectively, else the adder sums xsum, ysum, zsum. Outputs xo, yo and zo are bit 0 of X, Y and Z. Define xshift as the registered value lastx when S is 1, else bit R of X; yshift likewise from lasty and Y. Registers lastx and lasty (clear 0) load xshift and yshift every non-clear cycle.

A direction register D (clear 0) updates only when B is 0: in rotation mode it loads the inverse of (zi if M else zsum); otherwise it loads (yi if M else ysum).

Three instances of the library serial adder/subtractor iter_addsub (ports clk, sclr, a, b, first, sub, sum) are used, each with clk, sclr and first connected. The X adder has a connected to X bit 0, b connected to yshift, sub connected to D, sum connected to xsum. The Y adder has a connected to Y bit 0, b connected to xshift, sub connected to inverse of D, sum connected to ysum. The Z adder has a connected to Z bit 0, b connected to bit 0 of the 16-bit angle register A, sub connected to D, sum connected to zsum.

Angle register A (clear 0): when B is 0 it loads a constant chosen by R, else it shifts right with a 0 entering at bit 15. Constants in hexadecimal: R of 13 gives 3243; R of 0 gives 1DAC; 1 gives 0FAD; 2 gives 07F5; 3 gives 03FE; 4 gives 01FF; 5 gives 00FF; 6 gives 007F; 7 gives 003F; 8 gives 001F; 9 gives 000F; 10 gives 0007; 11 gives 0003; 12 gives 0001; 14 and 15 give 0.
