# Register map template: `<block>`

Bus: APB4 / AXI4-Lite, 32-bit data, byte-addressed, base `0x<BASE>`.
Unmapped reads return `0x0`; unmapped writes are ignored (or: `SLVERR` — state which).

Access types: `RO`, `RW`, `WO`, `W1C` (write 1 to clear), `W1S`, `RC` (read to clear), `WOS` (write-one-shot / self-clearing).

## Summary

| Offset | Name | Description |
|---|---|---|
| 0x000 | CTRL | Control |
| 0x004 | STATUS | Status |
| 0x008 | INT_STATUS | Interrupt status |
| 0x00C | INT_ENABLE | Interrupt enable |

## CTRL (0x000)

| Bits | Field | Access | Reset | Description |
|---|---|---|---|---|
| 31:8 | – | RO | 0 | Reserved |
| 7:4 | MODE | RW | 0x0 | 0 = bypass, 1 = scale, others reserved (behaviour: treated as bypass) |
| 1 | SOFT_RST | WOS | 0 | Write 1 to reset datapath; self-clears in 1 cycle |
| 0 | EN | RW | 0 | Block enable |

Side effects: changing MODE while EN=1 is undefined → document it or block the write.

## INT_STATUS (0x008)

| Bits | Field | Access | Reset | Description |
|---|---|---|---|---|
| 0 | DONE | W1C | 0 | Set when a job completes; IRQ = |(INT_STATUS & INT_ENABLE) |

## Machine-readable source

Keep the map in a single source (SystemRDL, IP-XACT, or a YAML/CSV) and generate
RTL, UVM RAL, C headers, and this document from it (PeakRDL, `regtool`,
or a project script). Never hand-maintain all four.

SystemRDL sketch (validate with `peakrdl` before relying on it):

```systemrdl
addrmap blk_regs {
  reg { field { sw=rw; hw=r; } EN[0:0] = 0;
        field { sw=w; hw=r; singlepulse; } SOFT_RST[1:1] = 0;
        field { sw=rw; hw=r; } MODE[7:4] = 0; } CTRL @ 0x0;
  reg { field { sw=rw; hw=w; onwrite=woclr; stickybit; intr; } DONE[0:0] = 0; } INT_STATUS @ 0x8;
};
```
