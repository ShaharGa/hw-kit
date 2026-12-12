# prio_encode

The module prio_encode is a purely combinational priority encoder with no parameters. It has a 6-bit input reqs and a 3-bit output out. When reqs is zero, out is 0. Otherwise out is the position of the lowest-numbered set bit of reqs counted from 1: if bit 0 is set out is 1; else if bit 1 is set out is 2; else if bit 2 is set out is 3; else if bit 3 is set out is 4; else if bit 4 is set out is 5; else (only bit 5 set) out is 6. Lower-numbered bits therefore have priority, and higher bits are ignored whenever a lower bit is set.
