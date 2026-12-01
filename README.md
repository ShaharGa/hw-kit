# hw-kit

Claude Code skills, subagents and an LSP plugin for hardware design: spec → RTL → UVM verification → review, with slang as the shared SystemVerilog front end. See `.claude/CLAUDE.md` for the layout.

## Hardware design kit (RTL + UVM)

| Kind | Name | Use for |
|---|---|---|
| Skill | `hw-flow` | Multi-agent flow, context packets (`context_pack.py`), work splitting and relay, contract monitor, efficiency monitor, workflow template |
| Skill | `hw-spec-docs` | Architecture spec, MAS, register map, vplan, review checklists |
| Skill | `rtl-design` | Synthesizable SystemVerilog, CDC/reset rules, vetted templates |
| Skill | `uvm-verification` | UVM testbenches, coverage, SVA, formal, regressions |
| Agent | `chip-lead` | Orchestrator: plans, fans out in parallel, keeps only handoffs |
| Agent | `chip-architect` | Requirements → architecture/MAS documents |
| Agent | `rtl-designer` | One submodule from its packet; slang, lint, smoke sim, synth check |
| Agent | `rtl-integrator` | Top level, wiring, filelist, full-block lint/synth |
| Agent | `bug-fixer` | One failure bucket from a fixer packet; bounded |
| Agent | `dv-engineer` | Spec → vplan → UVM testbench |
| Agent | `sim-triage` | Regressions and log triage → bucketed root causes |
| Agent | `rtl-reviewer` | Fresh-context, read-only review |
| Plugin | `slang-lsp` | slang-server as Claude Code's SystemVerilog LSP |
| MCP | `hw-tools` | Fallback when the LSP fails: cached `find_symbol` (drivers/reads) and `outline`; inline in the 4 SV agents only |

### Flow

```
chip-lead ─┬─► chip-architect ─► docs/<blk>/
           ├─► rtl-designer ──► rtl/<blk>/     ┐ in parallel,
           ├─► dv-engineer ───► tb/<blk>/      ┘ both from the spec
           ├─► sim-triage ────► reports/<blk>/
           └─► rtl-reviewer ──► findings
```

Agents exchange files, not transcripts. Each one returns a handoff of 25 lines or fewer.

### Setup (once per machine)

1. Clone the kit and link it into Claude Code (if `~/.claude/skills` or `~/.claude/agents` already exists, link the individual directories instead):
   `git clone https://github.com/ShaharGa/hw-kit ~/hw-kit`
   `ln -s ~/hw-kit/skills ~/.claude/skills`
   `ln -s ~/hw-kit/agents ~/.claude/agents`
2. slang Python bindings and the MCP SDK, used by the scripts and the hw-tools server:
   `pip install pyslang mcp`
3. Optional, for LSP: install the `slang-server` binary on PATH, then
   `claude plugin marketplace add ~/hw-kit` and
   `claude plugin install slang-lsp@hw-kit --scope user`

Other tools used when present: Verilator, Verible, Yosys with the slang frontend (`pip install yowasp-yosys`, synth via `read_slang -j 1`), SymbiYosys, cocotb.
Full UVM simulation needs VCS (kit-native through `simctl.py`, with Verdi waves and URG coverage), Questa, Xcelium, or Riviera-PRO. Set `HW_SIM=vcs` to run the whole flow on Synopsys tools; see `skills/hw-flow/references/synopsys.md`.

## License

MIT — see `LICENSE`.
