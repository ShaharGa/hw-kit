---
name: hw-flow
description: Orchestrate a multi-agent hardware flow — spec → RTL → UVM verification → review — with low context usage, using slang (CLI, pyslang, slang-server LSP) as the shared SystemVerilog front end. Use whenever a hardware task spans more than one stage or more than a couple of files (new block, feature across spec/RTL/testbench, regression triage, design review), when setting up slang / slang-server / filelists for a SystemVerilog project, or when the user asks to plan or coordinate RTL and verification work. Provides the agent roster, handoff contract, project layout, and compact-output scripts (slang_check.py, sv_outline.py, sim_summary.py).
---

# Hardware flow orchestration

The orchestrator (main conversation or the `chip-lead` agent) plans and
delegates; specialists do the reading and the heavy tool runs in their own
context and return a short handoff. **Files are the bus, not chat.**

## Agent roster

| Agent | Owns | Writes |
|---|---|---|
| `chip-architect` | Requirements, architecture, MAS, register map, `map.yaml` | `docs/<blk>/` |
| `rtl-designer` | One submodule (or a small block) from its packet; lint/smoke/synth loop | `rtl/<blk>/<sub>.sv` |
| `rtl-integrator` | Top level, submodule wiring, filelist, full-block lint/synth | `rtl/<blk>/<top>.sv`, `<blk>.f` |
| `dv-engineer` | vplan, reference model, testbench, UVM (split by deliverable) | `docs/<blk>/vplan.md`, `tb/<blk>/` |
| `sim-runner` | Build and run given tests/seeds via hw-sim; pass table only | `reports/<blk>/` |
| `sim-triage` | Run regressions, bucket failures by signature | `reports/<blk>/` |
| `bug-fixer` | One failure bucket, from a fixer packet; bounded | the files the fix needs |
| `timing-fixer` | One `timing_triage.py` cluster; equivalence-checked RTL fix, or a constraint/latency question; bounded | the files the fix needs |
| `rtl-reviewer` | Read-only review of one dimension | (returns findings only) |
| `chip-lead` | Plans, splits, builds packets, fans out, tracks status | `docs/<blk>/status.md` |

Models: `sim-runner` runs on `haiku` (low effort, pure runs); `chip-lead` and `sim-triage` on `sonnet` (coordination and log triage); architecture, RTL, DV, fixing and review inherit the session's strongest model.

## For orchestrators and specialists

**Orchestrator** (main conversation or `chip-lead`): read `references/orchestration.md`
before planning — the flow, context packets, work splitting and relay, time and cost
rules, and the RTL ↔ DV contract protocol live there. For people, the whole system with
block diagrams is in `references/architecture-spec.html` (open it in a browser).

**Specialists** follow only these, from that file:
- **Relay:** soft limit ~40 tool calls for design work, ~80 for mechanical work (runs,
  regressions, merges). At the limit with work left, write
  `docs/<blk>/progress/<agent>-<target>.md` (done, next, open, files) and return `STATUS: partial`.
- **Contract:** the shared packages and top ports are the RTL ↔ DV contract. Do not change
  them without saying so in the handoff (`CONTRACT: changed — …`); additive only unless agreed.
- **Builds and runs** go through the `hw-sim` MCP server when you have it (`build`, `regress`,
  `wait`, `results`): never start parallel builds yourself; one build with coverage on and
  faults behind plusargs; smoke on seeds 1-3 per change, 20 seeds only at milestones.

## Context budget rules (all agents)

0. **Always run specialists as the kit's agent types**, never as a generic
   agent. Tool definitions are about 85% of an agent's startup context: a generic
   or workflow agent loads every tool (measured: 69k tokens before doing any
   work; a built-in agent with a few tools removed: 53k). The kit agents' `tools:`
   allowlists load only the tools each one needs, with no MCP tools. Use
   `subagent_type: "<agent>"` with the Agent tool, or `agentType: "<agent>"` in
   a Workflow `agent()` call. Agents are discovered from `~/.claude/agents/`: link
   `agents/` there (Claude Code picks the link up, also mid-session).

1. **Outline before reading.** Use `sv_outline.py` (hierarchy, params, ports)
   and the LSP tool (go-to-definition, references, hover, symbols) to locate
   code; then `Read` only the line range needed. Never read a whole large RTL
   file, a generated file, or a library (UVM, VIP) to "get context".
2. **Compact tool output only.** Lint with `slang_check.py`, logs with
   `sim_summary.py`. Never `cat` a sim log or a raw lint dump; use `grep -m`,
   `tail -n` with small limits when you must look.
3. **Handoff ≤ 25 lines** in the format below. Details live in files.
4. **Pass paths, not content.** When delegating, give the agent file paths and
   the specific question; don't paste spec text into the prompt.
5. **One fresh agent per independent job**; resume (SendMessage) an agent for
   follow-ups on work it already loaded instead of spawning a new one.
6. **Don't duplicate delegated work.** Once delegated, the orchestrator waits
   for the handoff instead of re-reading the same files.

## Handoff contract (every specialist returns exactly this)

```
STATUS: done | blocked | partial
FILES: <paths written/changed>
CHECKS: <tool → result, e.g. "slang_check: 0 err 0 warn", "sim: 48/50 pass">
KEY FACTS: <≤ 8 bullets the next stage needs>
OPEN: <questions / bugs with owner, seed, file:line>
NEXT: <recommended next step>
```

## Project layout and the shared filelist

```
docs/<blk>/   spec.md  regs.md  vplan.md  status.md  map.yaml  contract.lock.json
              mas/overview.md  mas/<sub>.md  mas/if_<name>.md
              packets/<role>-<target>.md      (generated by context_pack.py)
              progress/<agent>-<target>.md    (relay notes)
rtl/<blk>/    <blk>_pkg.sv  <sub>.sv  <top>.sv
tb/<blk>/     *.sv  tests/
reports/<blk>/ lint.txt  regress.txt
<blk>.f       one filelist used by slang CLI, slang-server, simulators, and CI
.slang/server.json
```

The single `.f` filelist is the source of truth for compile order, include
dirs, and defines; every tool reads it so results agree. Whoever creates or
renames it also writes `.slang/server.json` (`flags: -f <blk>.f`) and
`.vscode/settings.json` (SV file associations) so the editor sees the same
design — see `references/slang-setup.md` § VS Code.

## Tools (scripts in this skill's `scripts/`)

| Script | Purpose |
|---|---|
| `slang_check.py [--exclude DIR] [--max N] -- <slang args>` | Elaborate + lint, filtered and capped; exit 0/1/2 |
| `sv_outline.py [--depth N] [--ports] -- <slang args>` | Elaborated hierarchy with resolved parameters |
| `sim_summary.py [--first N] LOG...` | PASS/FAIL, seed, counts, first distinct failures |
| `ai_perf_monitor.py RUN_DIR [--md F] [--watch S]` | AI efficiency of a multi-agent run: time, parallelism, tokens, peak/startup context, tool errors, retry loops, context hogs, outcome per agent, flags |
| `context_pack.py <role> --map docs/<blk>/map.yaml [target]` | Builds the agent's context packet; `affected` lists packets using given types |
| `contract_watch.py snapshot\|diff\|accept --lock F [--map M] -- <slang args>` | RTL↔DV contract monitor: field-level diff of package types/params and top ports; exit 3 on change |
| `req_trace.py --spec S [--vplan V] --rtl DIR.. --tb DIR.. [--require-cover]` | Every REQ reaches a vplan row, a named check, and (if `SVA`) an RTL assertion; exit 1 lists the gaps |
| `cov_report.py --reqs R --req-cov FILES [--vl-cov DAT --rtl DIR] [--metric m=c/t] [--min m=pct]` | Coverage closure: per-REQ functional status (TESTED/PARTIAL/UNTESTED/FAILING) apart from line/branch/condition/toggle/FSM code coverage; exit 1 on holes |
| `simctl.py [--sim vcs\|verilator] compile\|run\|regress\|waves\|trace` | One simulator interface: VCS (+Verdi FSDB/KDB, URG) or Verilator; regress merges coverage into `cov_report.py`; `trace` prints wave values as text (fsdbreport / VCD) |
| `timing_triage.py tier0\|tier1 --top T [-f F] (--budget L \| --period PS ...) [--lib L --sdc S]` | Open-source timing triage, no DC/FC: tier0 = Yosys logic levels per endpoint (seconds), tier1 = Yosys+ABC on a .lib + OpenSTA (or `--report` an OpenSTA report); classifies DEPTH/FANOUT/CDC/IO, clusters by register pair, gives RTL `src`; ranks paths, not signoff |
| `mutate.py --target F (-f F.f) --cmd "CMD" [--top T] [--drop-equivalent] [--min-kill 0.9]` | Mutation testing: injects one bug at a time (compare/logic/arith/const/negated if/stuck register), runs the regression, reports kill rate and each surviving mutant as a missing check |
| `ledger.py run NAME --deps P.. -- CMD` · `status --require N..` | Validation ledger: records each check with hashes of the files it covered; a later edit makes it STALE; `status` is the close-out gate |
| `equiv_check.py --top T --gold F.. --gate F.. [--reset R] [--steps N]` | Formal equivalence with Yosys (miter + SAT induction; register names may differ): EQUIVALENT / NOT_EQUIVALENT at cycle N / BOUNDED / TIMEOUT. For rewrites, timing fixes, spec round-trip and masked-block checks |
| `rtl_style_check.py [--tb] [--max-ops N] FILE.sv...` | House rules: body order, one signal per always_ff, max 4 operators per expression, wiring as concatenation/part-select (no constant shifts or constant masks), no one-line conditionals, declarations in one place, one per line, `logic` only, types in packages |

**Code navigation: LSP first, MCP as fallback.**
1. Use the `LSP` tool (slang-server via the `slang-lsp` plugin) for definition, references,
   hover, and symbols. It holds the design in memory and updates incrementally.
2. Fall back to the **hw-tools MCP server** (`mcp/hw_tools.py`) only when the LSP fails:
   no `LSP` tool in the session (cloud sessions don't start plugin language servers), an LSP
   error or timeout, an empty result for a symbol that exists, or a question the LSP can't
   answer — drivers separate from reads, or the hierarchy with resolved parameters.
   - `find_symbol(filelist, top, name)`: definition and type, drivers, reads, instances
   - `outline(filelist, top, depth, ports)`: elaborated hierarchy with resolved parameters
   Both cache the elaborated design and cap results at 6k characters. The server is defined
   inline in rtl-designer, dv-engineer, sim-triage, and rtl-reviewer only.
3. Never ask both for the same query. Lint, style, and log summaries are scripts, not MCP.

Run them as `python3 ~/.claude/skills/hw-flow/scripts/<name>.py`. They need `pip install
pyslang` (or a `slang` binary on PATH for `slang_check.py`).

Setup of slang, slang-server and the Claude Code LSP plugin:
`references/slang-setup.md`.

Teaching the agents an existing project's RTL house style (survey → rules →
checker → regeneration test, no fine-tuning): `references/house-style-onboarding.md`.

**Tool set.** Simulation always goes through `simctl.py`; the backend is
`$HW_SIM` (`vcs` or `verilator`), auto-selected as VCS when `vcs` is on PATH.
UVM runs on VCS; Verilator runs plain-SV testbenches. Synopsys equivalents for
lint/CDC (SpyGlass, VC SpyGlass), formal (VC Formal), waves (Verdi), coverage
(URG), and synthesis sanity (Design Compiler): `references/synopsys.md`. Agents
use the Synopsys tool when it is installed and the open-source one otherwise,
and say which one ran.

## Workflow template

`workflows/block-flow.js` runs this whole flow per block as a Workflow:
`Workflow({scriptPath: "~/.claude/skills/hw-flow/workflows/block-flow.js", args: {root, blocks: [{id, brief}], uvm, maxFixRounds}})`.
It uses the kit agent types (so their tool allowlists apply — link `agents/`
into `~/.claude/agents/`), briefs every agent with a packet, relays partial
agents, syncs the contract before regression, and bounds triage/fix rounds.
