# hw-flow orchestration reference

Read by the orchestrator (main conversation or `chip-lead`) before planning or delegating.
Specialists do not need it: the short rules they follow are in `SKILL.md`.

## Flow

1. **Spec** — `chip-architect` writes the addressable layout (hw-spec-docs:
   `spec.md`, `mas/overview.md`, `mas/<sub>.md`, `mas/if_<name>.md`, `map.yaml`)
   and the package. Resolve open questions with the user before RTL starts.
   Snapshot the contract (protocol below) and build every packet.
   **Spec gate**: an `rtl-reviewer` (dimension: spec, hw-spec-docs
   `references/review-spec.md`, corner-case list included) reviews before any
   RTL or DV starts. The architect answers every finding in the spec; at most 2
   rounds, then remaining questions go to the user. No build on an open spec.
2. **Build, split** — in parallel, each from its own packet (plus one **holdout**
   `dv-engineer` from the `dv-model` packet: a small spec-only test set in
   `tb/<blk>/holdout/` that no other DV agent or fixer ever sees — it catches
   tests that agree with the same AI's own bug):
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
5a. **Timing, bounded** — `timing_triage.py tier0` (and `tier1` when a .lib is
   available) on the integrated block; one fresh `timing-fixer` per cluster
   over budget, top clusters first, independent clusters in parallel. CDC/IO
   and latency proposals come back as `needs-decision` for the architect or
   the user. Re-run regression after any latency-changing fix.
6. **Review** — `rtl-reviewer`s in fresh contexts, one per dimension
   (functional/protocol; CDC/reset + verification gaps), from `reviewer` packets.
7. **Close** — `cov_report.py` over the final regression: functional (every REQ
   TESTED) and code coverage (line/branch/condition/toggle/FSM) as separate
   sections; vplan status, coverage, open bugs in `docs/<blk>/status.md`.
   Test strength: `mutate.py` on each RTL file against the regression
   (`--drop-equivalent`, gate `--min-kill 0.9`); each surviving mutant goes to
   `dv-engineer` as a missing check. Every check is recorded with
   `ledger.py run <name> --deps rtl/<blk> tb/<blk> -- <cmd>`; the block is done
   only when `ledger.py status --require lint regress holdout mutation` exits 0
   (all PASS, none STALE after a later edit). A holdout failure that the main
   regression missed is a test-quality finding, not only a bug: report it.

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

1. **Route by model.** Pure runs with no judgment — build, run a regression or a fault list
   from a given recipe, merge coverage, return the table — go to `sim-runner` (Haiku, low
   effort). Triage that needs judgment (bucketing, first-failure root cause) goes to
   `sim-triage` (Sonnet). The strong model is for spec decisions, root causes, RTL and
   testbench code. Never send a "run these tests" job to `dv-engineer`.
1a. **Do not start an agent for a small check.** Every agent pays ~16-23k tokens just to
   start (system prompt, skills, tool definitions) — measured, even with 0-1 tool calls.
   Do a one-command check yourself; batch several small jobs into one agent.
1b. **Protect the prompt cache.** Cache reads are the largest part of a task's cost; changing
   the model or effort in the middle of a conversation, or rewriting a shared brief, throws the
   cache away. Keep agent definitions and shared briefs (e.g. one `BRIEF.md` read by every
   agent of a stage) stable, and put per-agent differences at the end of the brief.
1c. **Each agent loads only what it uses.** `skills:` and `mcpServers:` in an agent file are
   loaded into every instance of it. Keep SKILL.md files short (details in references read on
   demand) and give an agent only the MCP servers it calls.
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

