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
| `sim-triage` | Run regressions, bucket failures by signature | `reports/<blk>/` |
| `bug-fixer` | One failure bucket, from a fixer packet; bounded | the files the fix needs |
| `rtl-reviewer` | Read-only review of one dimension | (returns findings only) |
| `chip-lead` | Plans, splits, builds packets, fans out, tracks status | `docs/<blk>/status.md` |

Models: `chip-lead` and `sim-triage` run on `sonnet` (coordination and log triage); architecture, RTL, DV, fixing and review inherit the session's strongest model.

## Flow

1. **Spec** — `chip-architect` writes the addressable layout (hw-spec-docs:
   `spec.md`, `mas/overview.md`, `mas/<sub>.md`, `mas/if_<name>.md`, `map.yaml`)
   and the package. Resolve open questions with the user before RTL starts.
   Snapshot the contract (protocol below) and build every packet.
   **Spec gate**: an `rtl-reviewer` (dimension: spec, hw-spec-docs
   `references/review-spec.md`, corner-case list included) reviews before any
   RTL or DV starts. The architect answers every finding in the spec; at most 2
   rounds, then remaining questions go to the user. No build on an open spec.
2. **Build, split** — in parallel, each from its own packet:
   one `rtl-designer` per submodule (asserting every REQ marked `SVA` as it
   writes the code); DV split by deliverable: reference model
   (`dv-model` packet) → self-checking testbench (via `simctl.py`, VCS or Verilator), one UVM agent per interface
   (`uvm-if` packets), UVM env + tests. DV never derives behaviour from RTL.
3. **Assemble** — `rtl-integrator` (`integrator` packet) writes the top and the
   filelist and runs full-block lint/synth. Contract diff → notify DV if changed.
4. **Integrate** — DV compiles the testbench against the RTL (slang first).
   **Trace gate**: `req_trace.py` must exit 0 (every REQ reaches a check; every
   `SVA` REQ has an RTL assertion) before regression starts. Gaps go back to
   DV (missing check) or the designer (missing assertion).
5. **Regress and fix, bounded** — `sim-triage` runs seeds and buckets failures;
   one fresh `bug-fixer` per bucket (`fixer` packet: signature, seed, code window,
   governing MAS); re-run; repeat until green or the round limit, then report.
   A bucket triaged as a **spec ambiguity** (model and RTL each defensible) goes
   to `chip-architect`, not a fixer: the spec is fixed first, then the losing side.
6. **Review** — `rtl-reviewer`s in fresh contexts, one per dimension
   (functional/protocol; CDC/reset + verification gaps), from `reviewer` packets.
7. **Close** — `cov_report.py` over the final regression: functional (every REQ
   TESTED) and code coverage (line/branch/condition/toggle/FSM) as separate
   sections; vplan status, coverage, open bugs in `docs/<blk>/status.md`.

## Context packets — every agent gets only its data

Never brief an agent with whole documents. Build its packet and pass the path:
`context_pack.py <role> --map docs/<blk>/map.yaml [target]` writes
`docs/<blk>/packets/<role>-<target>.md` containing only that target's MAS,
the text of its REQs, the package types it uses (resolved by slang), its
neighbours' ports (never their code), and the rules for its role.

| Role | Target | Packet holds |
|---|---|---|
| `designer` | submodule | its MAS, REQs, used types, neighbours' ports, tests, coding/declaration (+interface/cdc) rules |
| `integrator` | — | overview, all submodule ports, package, coding rules |
| `dv-model` | — | all REQs, overview, package, top ports — no RTL |
| `uvm-if` | interface | its protocol section, REQs, types, UVM rules |
| `fixer` | `--file F --line N --signature S --seed N --log L` | bug, ±40-line code window, log summary + excerpt, governing MAS, REQs |
| `reviewer` | `--files ... [--diff P]` | scope, diff, MAS of touched submodules, review checklist |

Packets warn above 10k tokens (exit 4): split the target. Brief = "Read
`<packet>`; read anything else only if it is insufficient, and say what was
missing." The monitor flags reads outside the packet; fix `map.yaml` then.
On a contract change, `contract_watch.py diff --map` lists the packets to rebuild.

## Work splitting and relay

Split a job across agents when it is expected to exceed **~40 turns or ~150k
context** (the monitor's flag thresholds) **and** its parts have a small
interface: per submodule, per deliverable, per failure bucket. Don't split
short jobs: each agent pays its startup again (output tokens — the largest
cost — don't shrink by splitting; re-read context does).

**Relay**: design work (architect, rtl-designer, dv-engineer writing code,
bug-fixer) has a soft limit of about 40 tool calls; mechanical work (sim-triage
running regressions, fault runs, coverage merges) about 80, because a successor
re-reads everything and hand-offs mid-run cost more than they save. When the
limit is reached with work left, it writes `docs/<blk>/progress/<agent>-<target>.md`
(done, next, open issues, files touched) and returns `STATUS: partial`. The
orchestrator starts a fresh agent with the packet plus that note. `maxTurns` in
the agent file is the hard backstop.

## Time and cost

1. **Route by model.** Mechanical work goes to `sim-triage` (Sonnet): running builds,
   regressions, fault-injection runs from a given recipe, coverage merges, log digests.
   The strong model is for spec decisions, root causes, RTL and testbench code.
   Never send a "run these tests" job to `dv-engineer`.
2. **Builds and runs go through the `hw-sim` MCP server** (`mcp/hw_sim.py`) when it is
   configured: it skips unchanged builds, queues jobs by measured memory and free cores,
   and returns the sim_summary digest instead of logs. Agents never start parallel
   builds themselves (4 parallel UVM builds exhaust 15 GB). `wait` blocks on a completion
   event: one call, no polling turns. Every job is kept in SQLite, so ask it before
   rerunning: `history` (a test's past runs), `flaky` (same command, both verdicts),
   `compare` (regression A vs B: new failures, fixed, changed signatures), `cost_report`
   (run and queue time, memory per block).
3. **One build serves many runs.** Build once with coverage on and every fault behind
   a plusarg (`+FAULT=<name>`); a separate build per fault or per metric is waste.
4. **Regression ladder.** Each change: smoke, seeds 1-3. Before a commit: every test,
   seeds 1-3. Milestone (or overnight): every test x 20 seeds with coverage and
   req_trace. Do not rerun 20 seeds to confirm a one-line env fix.
5. **One review per issue, not per block.** A defect class found in one block
   (e.g. `$error` not reaching the verdict) is checked across all blocks by one agent.
6. **Measure.** `scripts/ai_perf_monitor.py` per stage: tokens, tool calls, build and
   queue time. Optimize what the numbers show.

## Interface contract protocol (RTL ↔ DV)

The contract is every shared package's types and parameters plus the top
module's ports. RTL and DV work from it in parallel, so a change on one side
must reach the other immediately, not at integration.

1. **Freeze**: when the spec is done, the orchestrator snapshots it:
   `contract_watch.py snapshot --lock docs/<blk>/contract.lock.json -- -f <blk>.f --top <top>`
2. **Declare**: the designer may change the contract only when the design needs
   it, and must report it in the handoff (`CONTRACT: changed — <what and why>`).
3. **Monitor**: after every designer handoff, and always before integration, the
   orchestrator runs `contract_watch.py diff`. Exit 3 means the contract changed.
4. **Notify**: on a change, the orchestrator sends the DV agent the diff lines plus
   the designer's reason (resume the DV agent with SendMessage; in a Workflow,
   run a contract-sync stage with a DV agent before integration). An undeclared
   change also goes back to the designer: keep it or revert it.
5. **Spec stays the source of truth**: an accepted change is written into
   `docs/<blk>/mas.md` (and `spec.md` if a requirement moves) by the architect.
6. **Acknowledge**: DV updates the testbench, reference model, and UVM env, then writes
   the contract hash to `tb/CONTRACT_VERSION` and replies `CONTRACT ACK <hash>`.
7. **Re-baseline and gate**: the orchestrator runs `contract_watch.py accept`.
   Integration starts only when `tb/CONTRACT_VERSION` equals the lock's hash.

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
dirs, and defines; every tool reads it so results agree.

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
