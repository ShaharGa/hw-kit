# Architecture / Micro-architecture Spec template

Use §A for a system or subsystem, §B for each block. Delete sections that
genuinely do not apply and write "N/A — <reason>" rather than leaving them empty.

---

## §A — Architecture specification: `<subsystem>`

| Rev | Date | Author | Change |
|---|---|---|---|
| 0.1 | DD/MM/YYYY | | Initial draft |

### A.1 Overview
Purpose, context in the SoC, key features (bullets), non-goals.

### A.2 Requirements
| ID | Requirement | Source | Priority |
|---|---|---|---|
| REQ-SUB-001 | The subsystem shall sustain 25.6 GB/s read bandwidth at 800 MHz. | PRD §3 | Must |
| REQ-SUB-PPA-001 | Each block shall close at 800 MHz (1250 ps) with at most 20 logic levels per pipeline stage. | PRD §5 | Must |
| REQ-SUB-PPA-002 | Total area shall not exceed 0.35 mm² (≈ 180k NAND2 eq.), of which ≤ 40k flops. | PRD §5 | Must |
| REQ-SUB-PPA-003 | Idle dynamic power shall be < 5% of active: all datapath registers clock-gated or enable-held when idle. | PRD §6 | Should |

### A.3 Block diagram
```mermaid
flowchart LR
  host[Host IF<br/>AXI4 128b] --> xbar[Crossbar]
  xbar --> blkA[Block A]
  xbar --> blkB[Block B]
  blkA --> mem[(SRAM 64 KiB)]
```

### A.4 Partitioning
| Block | Function | Clock domain | Est. area | Owner |
|---|---|---|---|---|

### A.5 Data flow and performance
Main flows, bandwidth/latency budget per stage, bottleneck analysis,
buffering (with the depth calculation shown).

### A.6 Clocks, resets, power
Domain table (name, frequency, source, relationship). CDC list. Reset tree and
sequencing. Power domains / gating / retention.

### A.7 Programming model
Register blocks, interrupts, DMA descriptors, boot/initialisation sequence.

### A.8 Debug, DFT, safety, security
Debug visibility, scan/MBIST assumptions, ECC/parity, safety mechanisms, access control.

### A.9 Open questions
| # | Question | Owner | Due | Resolution |
|---|---|---|---|---|

---

## §B — Micro-architecture specification: `<block>`

With the addressable layout (hw-spec-docs SKILL), B.1–B.6 and B.8–B.11 for the
whole block go in `mas/overview.md`, and each submodule gets its own
`mas/<sub>.md` with: Behaviour, FSM, Timing/latency, Error handling, and a
mandatory `## Ports` table (exact names, directions, widths, package types).

| Rev | Date | Author | Change |
|---|---|---|---|

### B.1 Overview
One paragraph. Upstream spec reference and the REQ IDs this block owns.

### B.2 Parameters
| Name | Default | Legal range | Description |
|---|---|---|---|
| DATA_W | 32 | 8–512, multiple of 8 | Stream data width |

### B.3 Interfaces
For each interface:

| Signal | Dir | Width | Domain | Reset | Description |
|---|---|---|---|---|---|
| s_valid | in | 1 | clk | – | Input data valid |

Protocol: name/version (e.g. AXI4-Stream), deviations, back-pressure rules,
error signalling. Timing diagram (WaveDrom).

### B.4 Micro-architecture
- Block diagram of internal structure (Mermaid or ASCII).
- Pipeline: stage-by-stage table (stage, operation, registers, timing-critical?).
- Storage: memories/FIFOs with depth justification.
- FSMs: `stateDiagram-v2` with every transition labelled by its condition.
- Arbitration / ordering / hazard handling.
- **PPA decision table** — every choice that sets power, performance or area.
  The RTL implements these; it never re-decides them.

  | Decision | Options considered | Choice | PPA reason | Parameter |
  |---|---|---|---|---|
  | Multiplier pipeline | 1 / 2 / 3 stages | 2 | 3-stage meets 20 levels at 1250 ps but adds latency REQ-X-004 forbids; 2 fits | `MUL_STAGES=2` |
  | MAC units | 1 shared (arbitrated) / 4 per lane | 1 shared | Lanes average 20% utilisation; saves ~3 multipliers of area | `NUM_MAC=1` |
  | Reorder buffer | flops / SRAM macro | SRAM | 64×128 = 8 Kbit, above the flop crossover for this library | `ROB_SRAM=1` |
  | FSM encoding | binary / one-hot | one-hot | 6 states on the critical select path | — |
  | Datapath gating | none / enable-held / clock gate | enable-held operands + tool-inserted ICGs | 80% idle profile | — |

### B.5 Performance
Latency (min/typ/max cycles), throughput, conditions under which it degrades.

### B.6 Clocks and resets
Domains used, every CDC crossing with scheme (see rtl-design `cdc-reset.md`),
reset values of all architecturally visible state.

### B.7 Registers
Link to register map; list fields this block implements and side effects.

### B.8 Error handling
Every error condition: detection, reporting (status/interrupt), recovery.

### B.9 Verification considerations
Hard-to-reach corners, recommended assertions, what formal should prove.

### B.10 Implementation notes
Target is ASIC. Timing-critical paths at the target frequency, expected area/flop
count, SRAM macros vs flop arrays, synthesis constraints (SDC), DFT notes (scan, MBIST).

### B.11 Open questions
| # | Question | Owner | Due | Resolution |
|---|---|---|---|---|
