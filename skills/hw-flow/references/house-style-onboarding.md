# Onboarding an existing RTL project's house style (no training)

Goal: `rtl-designer` writes new RTL that looks written by a senior engineer of
that project — same structure, naming, idioms, reuse — enforced by checks, not
by memory. Everything below lives in the **project's** repo, never in this kit:
the rules are project-specific.

Why not fine-tuning: a few hundred files is too little data (the model memorises),
it goes stale on every convention change, a small open model writes worse RTL
than a large one following written rules, and a learned rule can't be audited.
Consider it only for thousands of modules plus a hard on-premises requirement.

## Phase 0 — Inputs (from the user)
1. Repo access, and confirmation that company policy allows the code in the session.
2. Filelist / top modules: what is live vs dead or legacy.
3. The 5–10 modules the user considers "the way we do it" — the most valuable input.
4. Existing coding guideline, lint waivers, review checklists.

## Phase 1 — Survey (automated, read-only)
1. `sv_outline.py` over every module: ports, params, instances, always blocks, FSMs.
2. Measure conventions with frequency counts:
   - Naming: prefixes/suffixes (`_q/_d`, `i_/o_`, `_n`), module/file naming.
   - Reset: sync/async, polarity, which flops get reset.
   - Clocking/CDC: synchronizer cells, clock-gating cells and how they are coded.
   - Interfaces: valid/ready style, SV `interface` vs flat ports, struct ports.
   - Packages/typedefs, parameter style, FSM coding, assertion macros, generate style.
   - Reuse: library cells instantiated (FIFOs, arbiters, RAM wrappers) vs written inline.
3. List where the project disagrees with itself (two or more competing styles).

Deliverable: survey report — each convention, how dominant, example files, conflicts.

## Phase 2 — Decide (user, ~30 min)
1. Pick the winner for each conflict.
2. Mark legacy directories the agents must not imitate.

## Phase 3 — Write the house style (in the project repo)
1. `.claude/skills/<proj>-rtl-style/SKILL.md` — description triggers on any RTL
   work in the repo. Short rules, each one line plus a good/bad example, and what
   to reuse ("never write a FIFO, instantiate `<lib>_fifo`").
2. `references/patterns.md` — table: pattern → canonical file → when to use.
3. `references/catalog.md` — generated, one line per module (name, purpose, key
   ports). The agent searches it for the 2–3 nearest modules before writing a
   new one: retrieval without a vector DB.
4. Two- or three-line pointer in the project's `CLAUDE.md`.

## Phase 4 — Enforce
1. `tools/house_style_check.py` for every mechanical rule (naming, reset style,
   banned constructs, required asserts). Non-mechanical rules stay in the skill
   for review.
2. Run it on the existing code first; violations in the canonical files mean the
   rule is wrong — fix the rule.
3. Wire it into the `rtl-designer` lint step next to slang and Verilator, so a
   violation fails the build.

## Phase 5 — Validate
1. Regeneration test: 3 existing modules not used as examples. Give the agent
   only their spec and ports, regenerate, compare with `equiv_check.py`
   (behaviour), the checker (style) and an `rtl-reviewer` pass.
2. Masked-block test (stricter than a style diff — it checks the agent
   understands the code, not only its look): pick 10–20 `always` blocks,
   `assign` groups and submodule instances from modules not used as examples;
   replace each, one at a time, with `// [MASKED]`; a fresh agent restores it
   using only the masked file, the house style and the catalog; check with
   `equiv_check.py --gold <original> --gate <restored> --top <module>`.
   Target: ≥ 90% `EQUIVALENT`/`BOUNDED`. Failures are mostly control (FSM,
   handshake priority) or datapath constants — add the missing idiom to
   `patterns.md`. (Method: RTL-BenchLS masked-content task, arXiv 2606.08976.)
3. New-block test: one small block the user actually needs.
4. Pass criteria: zero checker violations; every library cell reused, not
   rewritten; reviewer findings about logic only, not style.
5. Each miss → patch rule or pattern, rerun.

## Phase 6 — Maintenance
1. Regenerate `catalog.md` by script after merges.
2. A style correction a reviewer makes twice becomes a rule plus a check.

Effort: phases 1, 3, 4, 5 are about one agent-day for a few hundred files; the
user's time is phase 0 and the phase 2 decisions.
