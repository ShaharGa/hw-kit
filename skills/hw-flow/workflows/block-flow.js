export const meta = {
  name: 'hw-block-flow',
  description: 'Split, packet-briefed hardware flow per block: spec + spec gate, parallel submodule RTL + DV, integrate + trace gate, bounded triage/fix, review',
  whenToUse: 'Build one or more hardware blocks end to end with the hw-flow kit agents (requires the hw-kit agents linked before session start). args: {root, blocks:[{id, brief}], uvm, maxFixRounds, sim: vcs|verilator}',
  phases: [
    { title: 'Spec', detail: 'chip-architect: addressable spec, map.yaml, package, packets, contract snapshot; spec gate review (corner cases), max 2 rounds' },
    { title: 'Build', detail: 'one rtl-designer per submodule; DV reference model, testbench, UVM agents in parallel' },
    { title: 'Assemble', detail: 'rtl-integrator: top level, filelist, full lint/synth; contract sync to DV; req_trace gate' },
    { title: 'Regress', detail: 'sim-triage buckets failures; one bug-fixer per bucket; bounded rounds' },
    { title: 'Review', detail: 'rtl-reviewers per dimension, then bug-fixers on confirmed findings' },
  ],
}

// args: { root: '/abs/path/project', blocks: [{ id: 'axi_dma', brief: 'scope text' }], uvm: '/abs/uvm/src', maxFixRounds: 5, sim: 'vcs' | 'verilator' }
const ROOT = args.root
const UVM = args.uvm || ''
const MAX_ROUNDS = args.maxFixRounds || 5
const S = '~/.claude/skills/hw-flow/scripts'
const SIM = args.sim || 'verilator'   // 'vcs' runs the whole flow on Synopsys tools (VCS, Verdi, URG)

const HANDOFF = { type: 'object', properties: {
  status: { type: 'string', enum: ['done', 'partial', 'blocked'] },
  files: { type: 'array', items: { type: 'string' } },
  checks: { type: 'array', items: { type: 'string' } },
  key_facts: { type: 'array', items: { type: 'string' } },
  open: { type: 'array', items: { type: 'string' } },
  progress_note: { type: 'string' },
  contract_changed: { type: 'boolean' } },
  required: ['status', 'files', 'checks', 'key_facts', 'open'] }

const SPEC_OUT = { type: 'object', properties: {
  status: { type: 'string', enum: ['done', 'partial', 'blocked'] },
  map: { type: 'string' }, top: { type: 'string' },
  submodules: { type: 'array', items: { type: 'string' } },
  interfaces: { type: 'array', items: { type: 'string' } },
  open: { type: 'array', items: { type: 'string' } },
  progress_note: { type: 'string' } },
  required: ['status', 'map', 'top', 'submodules', 'interfaces', 'open'] }

const TRIAGE_OUT = { type: 'object', properties: {
  seeds_run: { type: 'integer' }, seeds_passed: { type: 'integer' },
  coverage: { type: 'object', properties: { functional: { type: 'string' }, code: { type: 'string' } } },
  buckets: { type: 'array', items: { type: 'object', properties: {
    signature: { type: 'string' }, count: { type: 'integer' }, seed: { type: 'string' },
    suspected: { type: 'string' }, owner: { type: 'string', enum: ['rtl', 'tb', 'spec'] },
    packet: { type: 'string' } },
    required: ['signature', 'count', 'seed', 'packet'] } } },
  required: ['seeds_run', 'seeds_passed', 'buckets'] }

const TRACE_OUT = { type: 'object', properties: {
  status: { type: 'string', enum: ['clean', 'gaps'] },
  rtl_sva_gaps: { type: 'array', items: { type: 'string' } },
  open: { type: 'array', items: { type: 'string' } } },
  required: ['status', 'rtl_sva_gaps', 'open'] }

const REVIEW_OUT = { type: 'object', properties: {
  findings: { type: 'array', items: { type: 'object', properties: {
    severity: { type: 'string', enum: ['critical', 'major', 'minor'] },
    file_line: { type: 'string' }, issue: { type: 'string' }, confirmed: { type: 'boolean' },
    packet: { type: 'string' } },
    required: ['severity', 'file_line', 'issue', 'confirmed'] } } },
  required: ['findings'] }

// Relay: a partial agent hands off to a fresh one with the same brief + its progress note.
async function relay(agentType, prompt, opts, hops = 3) {
  let r = await agent(prompt, { ...opts, agentType })
  let n = 0
  while (r && r.status === 'partial' && n < hops) {
    n++
    log(`${opts.label}: relay ${n} (${r.progress_note || 'no note'})`)
    r = await agent(`${prompt}\n\nYou are relay successor #${n}. Read the progress note ${r.progress_note || '(none returned — inspect docs/<blk>/progress/)'} first and continue from it; do not redo finished work.`,
      { ...opts, agentType, label: `${opts.label}#${n}` })
  }
  return r
}

const brief = (packet, extra) => `Read your context packet ${packet} first. ${extra}
Return the hw-flow handoff.`

const results = await pipeline(args.blocks,
  // ---------------- Spec
  b => relay('chip-architect', `Specify block ${b.id} in ${ROOT}: ${b.brief}
Write the addressable layout under ${ROOT}/docs/${b.id}/ (spec.md, mas/overview.md, mas/<sub>.md with ## Ports, mas/if_<name>.md, regs.md if CSRs, map.yaml) and the package ${ROOT}/rtl/${b.id}/${b.id}_pkg.sv. Partition so every designer packet is under budget (run python3 ${S}/context_pack.py designer --map ${ROOT}/docs/${b.id}/map.yaml <sub>). Then build all packets (designer per submodule, integrator, dv-model, uvm-if per interface) and snapshot the contract: python3 ${S}/contract_watch.py snapshot --lock ${ROOT}/docs/${b.id}/contract.lock.json -- -I ${ROOT}/common ${ROOT}/rtl/${b.id}/${b.id}_pkg.sv --top <top if it exists, else omit>.`,
    { label: `spec:${b.id}`, phase: 'Spec', schema: SPEC_OUT }).then(async spec => {
    // Spec gate: corner-case review before any RTL/DV; the architect answers in the spec.
    if (!spec || spec.status === 'blocked') return spec
    for (let round = 1; round <= 2; round++) {
      const rev = await agent(`Spec gate for ${b.id}, round ${round}. Dimension: spec. Review ${ROOT}/docs/${b.id}/spec.md and ${ROOT}/docs/${b.id}/mas/ against the hw-spec-docs checklist references/review-spec.md — walk the whole corner-case list and cite the REQ that answers each item. Report only real gaps or ambiguities (two defensible readings). Do not review style.`,
        { label: `spec-review:${b.id}:r${round}`, phase: 'Spec', agentType: 'rtl-reviewer', schema: REVIEW_OUT })
      const open = (rev?.findings || []).filter(f => f.severity !== 'minor')
      if (open.length === 0) break
      log(`${b.id} spec gate r${round}: ${open.length} finding(s)`)
      const fix = await relay('chip-architect', `Resolve these spec-gate findings for ${b.id} by changing the REQ text in ${ROOT}/docs/${b.id}/spec.md (and the MAS/package where affected), then rebuild the affected packets and re-snapshot the contract. If a finding needs a product decision, list it under open with your working assumption.\n${open.map(f => `- [${f.severity}] ${f.file_line}: ${f.issue}`).join('\n')}`,
        { label: `spec-fix:${b.id}:r${round}`, phase: 'Spec', schema: HANDOFF })
      spec.open = [...(spec.open || []), ...(fix?.open || [])]
    }
    return spec
  }),

  // ---------------- Build (all parallel inside the block)
  (spec, b) => {
    if (!spec || spec.status === 'blocked') return { spec, blocked: true }
    const P = `${ROOT}/docs/${b.id}/packets`
    return parallel([
      ...spec.submodules.map(sub => () => relay('rtl-designer',
        brief(`${P}/designer-${sub}.md`, `Implement submodule ${sub} of ${b.id} in ${ROOT}/rtl/${b.id}/${sub}.sv. Only this submodule.`),
        { label: `rtl:${b.id}:${sub}`, phase: 'Build', schema: HANDOFF })),
      () => relay('dv-engineer',
        brief(`${P}/dv-model-all.md`, `Write ${ROOT}/docs/${b.id}/vplan.md and the reference model plus the self-checking testbench in ${ROOT}/tb/${b.id}/ (tb.f, top tb_top, +seed, final "TEST PASSED"/"TEST FAILED" and UVM_ERROR/UVM_FATAL summary lines, req_cov_pkg reporting, +WAVES dump block). It must run through python3 ${S}/simctl.py on ${SIM} (compile -f tb/${b.id}/tb.f --top tb_top --cov).`),
        { label: `dv:${b.id}:model+tb`, phase: 'Build', schema: HANDOFF }),
      ...spec.interfaces.map(itf => () => relay('dv-engineer',
        brief(`${P}/uvm-if-${itf}.md`, `Write the UVM agent for interface ${itf} in ${ROOT}/tb/${b.id}/uvm/agents/${itf}/; compile-check with slang against ${UVM}.`),
        { label: `uvm:${b.id}:${itf}`, phase: 'Build', schema: HANDOFF })),
    ]).then(r => ({ spec, build: r }))
  },

  // ---------------- Assemble + contract sync
  async (st, b) => {
    if (st.blocked) return st
    const P = `${ROOT}/docs/${b.id}/packets`
    const integ = await relay('rtl-integrator',
      brief(`${P}/integrator-all.md`, `Write top ${st.spec.top} and ${ROOT}/rtl/${b.id}/${b.id}.f; full-block slang, style, lint (Verilator, or SpyGlass/VC SpyGlass when installed), synthesis sanity (Yosys read_slang, or Design Compiler when installed).`),
      { label: `integrate:${b.id}`, phase: 'Assemble', schema: HANDOFF })
    const sync = await agent(`Contract sync for ${b.id}: run python3 ${S}/contract_watch.py diff --lock ${ROOT}/docs/${b.id}/contract.lock.json --map ${ROOT}/docs/${b.id}/map.yaml -- -I ${ROOT}/common -f ${ROOT}/rtl/${b.id}/${b.id}.f --top ${st.spec.top}. If unchanged, write the hash to ${ROOT}/tb/${b.id}/CONTRACT_VERSION and return. If changed: check each change against the spec (report contradictions as open), update the reference model, testbench and UVM env, re-run their slang compile, run contract_watch accept, write the new hash to tb/CONTRACT_VERSION. Also write the UVM env + tests (${ROOT}/tb/${b.id}/uvm/) using the interface agents, compile-checked with slang against ${UVM}.`,
      { label: `contract+env:${b.id}`, phase: 'Assemble', agentType: 'dv-engineer', schema: HANDOFF })
    // Trace gate: every REQ reaches a check; SVA REQs have RTL assertions. Bounded.
    let trace = null
    for (let round = 1; round <= 2; round++) {
      trace = await agent(`Trace gate for ${b.id}, round ${round}: run python3 ${S}/req_trace.py --spec ${ROOT}/docs/${b.id}/spec.md --vplan ${ROOT}/docs/${b.id}/vplan.md --rtl ${ROOT}/rtl/${b.id} --tb ${ROOT}/tb/${b.id}. Fix every NO_VPLAN / NO_VPLAN_CHECK / NO_CHECK gap yourself: add the missing vplan row and a real check that names the REQ (or a // checks: comment above the generic compare that really checks it — never a comment alone). Re-run slang on what you touched and re-run req_trace. Return status clean or gaps, the REQ IDs still flagged NO_RTL_SVA, and anything you could not check under open.`,
        { label: `trace:${b.id}:r${round}`, phase: 'Assemble', agentType: 'dv-engineer', schema: TRACE_OUT })
      if (!trace || trace.status === 'clean' || trace.rtl_sva_gaps.length === 0) break
      await relay('rtl-designer', `Add RTL assertions for ${b.id} REQs ${trace.rtl_sva_gaps.join(', ')} (marked SVA in ${ROOT}/docs/${b.id}/spec.md) via assert_defines.svh macros in the owning submodule, REQ ID on the assertion line (rtl-design coding-rules rule 17). Re-run slang, rtl_style_check, Verilator lint and a smoke sim. A failing assertion is a bug: report it under open, do not weaken the assertion.`,
        { label: `sva:${b.id}:r${round}`, phase: 'Assemble', schema: HANDOFF })
    }
    return { ...st, integ, sync, trace }
  },

  // ---------------- Regress: triage -> one fixer per bucket, bounded rounds
  async (st, b) => {
    if (st.blocked) return st
    let last = null
    for (let round = 1; round <= MAX_ROUNDS; round++) {
      const tri = await agent(`Round ${round} for ${b.id}: compile and run the regression with python3 ${S}/simctl.py --sim ${SIM} --out ${ROOT}/build/${b.id}/${SIM} (compile -f ${ROOT}/tb/${b.id}/tb.f --top tb_top --cov${SIM === 'vcs' ? ' --uvm --cov-scope tb_top.u_dut' : ''}; regress, 30 seeds + directed tests, --reqs ${ROOT}/build/${b.id}/reqs.txt from req_trace.py --emit-reqs), summarize with sim_summary.py (INFRA = tool/licence problem, not a bucket), bucket failures by signature; set owner=spec when the reference model and the RTL each follow a defensible reading of the spec. For each bucket build a fixer packet: python3 ${S}/context_pack.py fixer --map ${ROOT}/docs/${b.id}/map.yaml --file <suspected file> --line <n> --signature "<sig>" --seed <seed> --log <log> --out ${ROOT}/docs/${b.id}/packets/fixer-r${round}-<k>.md. Also run python3 ${S}/cov_report.py over the runs (functional per-REQ coverage and code coverage kept separate, see uvm-verification references/coverage-closure.md) and return its two summary lines as coverage. Return the buckets with their packet paths.`,
        { label: `triage:${b.id}:r${round}`, phase: 'Regress', agentType: 'sim-triage', schema: TRIAGE_OUT })
      last = tri
      if (!tri || tri.buckets.length === 0) break
      log(`${b.id} round ${round}: ${tri.seeds_passed}/${tri.seeds_run} pass, ${tri.buckets.length} bucket(s)`)
      await parallel(tri.buckets.map((k, i) => () => k.owner === 'spec'
        // Spec ambiguity: the architect decides in the spec first, then a fixer aligns the losing side.
        ? relay('chip-architect', `Spec ambiguity in ${b.id} (${k.signature}, seed ${k.seed}): ${k.suspected || ''}. Decide the behaviour, change the REQ text in ${ROOT}/docs/${b.id}/spec.md, and say which side (RTL or reference model/TB) must change.`,
            { label: `spec-fix:${b.id}:r${round}:${i}`, phase: 'Regress', schema: HANDOFF }, 1)
          .then(d => relay('bug-fixer', brief(k.packet, `The architect resolved this ambiguity in the spec: ${(d?.key_facts || []).join(' ')}. Make the code match the updated spec (${k.signature}).`),
            { label: `fix:${b.id}:r${round}:${i}`, phase: 'Regress', schema: HANDOFF }, 1))
        : relay('bug-fixer',
          brief(k.packet, `Fix this one failure bucket (${k.signature}).`),
          { label: `fix:${b.id}:r${round}:${i}`, phase: 'Regress', schema: HANDOFF }, 1)))
    }
    return { ...st, regress: last }
  },

  // ---------------- Review per dimension, then fix confirmed findings
  async (st, b) => {
    if (st.blocked) return st
    const dims = ['functional and protocol correctness vs the spec', 'CDC/reset, synthesis hazards, and verification gaps']
    const reviews = await parallel(dims.map((d, i) => () => agent(`Review ${b.id} for: ${d}. Build your packet: python3 ${S}/context_pack.py reviewer --map ${ROOT}/docs/${b.id}/map.yaml --files <rtl and tb files> --out ${ROOT}/docs/${b.id}/packets/reviewer-${i}.md, then read it. Confirm critical/major findings with a directed seed or trace. For each confirmed finding also build a fixer packet (context_pack.py fixer ...) and return its path.`,
      { label: `review:${b.id}:${i}`, phase: 'Review', agentType: 'rtl-reviewer', schema: REVIEW_OUT })))
    const confirmed = reviews.filter(Boolean).flatMap(r => r.findings).filter(f => f.confirmed && f.severity !== 'minor' && f.packet)
    const fixes = await parallel(confirmed.map((f, i) => () => relay('bug-fixer',
      brief(f.packet, `Fix review finding: ${f.issue} (${f.file_line}).`),
      { label: `fix:${b.id}:review:${i}`, phase: 'Review', schema: HANDOFF }, 1)))
    return { block: b.id, regress: st.regress, trace: st.trace, findings: confirmed.length, fixes: fixes.filter(Boolean).length }
  },
)

return results.map((r, i) => r || { block: args.blocks[i].id, failed: true })
