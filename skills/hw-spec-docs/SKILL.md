---
name: hw-spec-docs
description: Write and maintain hardware design documents — architecture and micro-architecture specifications (MAS), interface/protocol specs, register maps, verification plans (vplan), design-review checklists, and block/timing diagrams for ASIC or FPGA blocks. Use whenever the user asks to write, update, review, or reverse-engineer a spec, MAS, design doc, register description, vplan, test plan, block diagram, or waveform for hardware, or to derive documentation from existing RTL. Produces traceable requirements (REQ IDs) that link spec → RTL → vplan → coverage.
---

# Hardware specification documents

A spec is the contract between architecture, design, verification, firmware,
and physical design. Write it so each of those readers can work from it alone.

## Document types and templates

| Document | Template | Written by / when |
|---|---|---|
| Architecture spec (system/subsystem) | `references/mas-template.md` §A | Architect, before partitioning |
| Micro-architecture spec (MAS) per block | `references/mas-template.md` §B | Designer, before RTL |
| Register map | `references/register-map-template.md` | With MAS; source of RAL and headers |
| Verification plan (vplan) | `references/vplan-template.md` | DV, from the spec, in parallel with RTL |
| Review checklists | `references/review-spec.md`, `review-rtl.md`, `review-dv.md` | Spec, RTL, and DV reviews |

## Rules

1. **Requirements are numbered**: `REQ-<BLOCK>-<NNN>`, one testable statement
   each, using "shall". Vplan items reference them (`VP-<BLOCK>-<NNN>` →
   `REQ-…`), so every requirement is traceable to a check and a coverage item.
   Each REQ row ends with its verification method (`Sim`, `SVA`, `Formal`,
   `Inspection`, `Build`); `SVA` means the designer asserts it in RTL.
   `req_trace.py` (hw-flow) enforces the chain.
2. **Numbers, not adjectives**: clock frequencies, latency in cycles,
   throughput, depths, widths, area/power budgets, with units.
3. **Every interface fully defined**: signal table (name, dir, width, clock
   domain, reset value, description), protocol, timing diagram, error
   behaviour, back-pressure behaviour.
4. **Clock and reset section is mandatory**: domains, frequencies, relationships,
   every CDC crossing with its scheme, reset sources and sequencing.
5. **State open issues explicitly** in an "Open questions" table with an owner
   — never paper over an ambiguity.
6. **Diagrams as code** so they diff in git:
   - Block / flow / FSM diagrams: Mermaid (`flowchart`, `stateDiagram-v2`).
   - Timing: WaveDrom JSON in a ```` ```wavedrom ```` block.
7. **Version table** at the top: revision, date (DD/MM/YYYY), author, change.
8. **Target is always ASIC.** Do not ask ASIC vs FPGA; specify the ASIC items
   instead — target frequency, process/library if known, area and power
   budget, memory type (SRAM macro vs flops), DFT (scan, MBIST) assumptions.
9. **PPA targets are requirements, not prose.** Every block spec has REQ rows
   (`REQ-<BLK>-PPA-NNN`) for: target frequency and the **logic-level budget
   per pipeline stage** (from the period and the library's typical gate
   delay; it is the `--budget` of `timing_triage.py`); area budget (flop
   count and gates in NAND2 equivalents); storage implementation per memory
   (SRAM macro or flops, with the reason); power intent (activity profile,
   where clock gating and operand isolation apply, idle behaviour).
   Verification method `Build` (checked by `timing_triage.py` and synthesis).
10. **Micro-architecture decisions are made in the MAS, not in the RTL.** The
   MAS §B.4 decision table records every choice that sets PPA — pipeline depth
   vs period, area vs throughput (shared vs replicated units), FSM encoding,
   widths from value ranges, which `ready`/valid paths are registered, storage
   type, gating — with the options considered, the choice, the PPA reason and
   the parameter that selects it. The RTL designer implements decisions; a
   choice the table doesn't make goes back to the architect as a question.

## Where the document goes

- Default: Markdown in the project repo under `docs/<block>/` next to the RTL,
  so spec and code are versioned together.
- **Addressable layout** (required when agents implement the block), so each
  agent gets only its own piece through a context packet (hw-flow skill):
  ```
  docs/<blk>/spec.md            requirements only, one REQ per row
  docs/<blk>/mas/overview.md    partition table, block diagram, data flow, top ports
  docs/<blk>/mas/<sub>.md       one per submodule: behaviour, FSMs, timing, "## Ports"
  docs/<blk>/mas/if_<name>.md   one per external interface: protocol, types
  docs/<blk>/regs.md            register map
  docs/<blk>/map.yaml           routing table (references/map-template.yaml)
  ```
- **Size budgets**: one submodule MAS file ≤ ~2.5k tokens (about 250 lines);
  `overview.md` ≤ ~3k tokens; requirement rows one or two sentences. A
  submodule that doesn't fit is two submodules. Write what an implementer needs —
  behaviour, interfaces, numbers — not tutorials. Check with
  `context_pack.py designer --map docs/<blk>/map.yaml <sub>` (warns over budget).
- If the user wants a shareable, commentable document instead, use the docs
  skill/connector; if they ask for Word/PDF, use that format's skill.

## Reverse-engineering a spec from RTL

When documenting existing RTL: extract ports, parameters, FSMs, clock/reset
domains, and register decode mechanically; then mark every behavioural
statement inferred from code as **[derived from RTL — confirm]**. A spec derived
from code documents what it does, not what it should do — say so.

## WaveDrom quick reference

```wavedrom
{ "signal": [
  { "name": "clk",   "wave": "p......." },
  { "name": "valid", "wave": "01..0.1." },
  { "name": "ready", "wave": "1.01..1." },
  { "name": "data",  "wave": "x3.4x.5x", "data": ["D0", "D1", "D2"] }
],
  "head": { "text": "valid/ready: D0 stalled one cycle" } }
```
