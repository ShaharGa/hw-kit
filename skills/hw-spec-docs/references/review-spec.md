# Spec review checklist

Run by an `rtl-reviewer` (dimension: spec) **before any RTL or DV starts**. The
spec passes the gate only with zero open findings and zero open questions; a
question only the user can answer stops the flow and goes to the user.

## Form
- [ ] Every requirement has an ID, is testable, uses numbers with units.
- [ ] Every REQ row has a Verification column: `Sim`, `SVA`, `Formal`, `Inspection`,
      or `Build` (compile/lint). Invariants (ordering, sticky flags, one-hot,
      "never X after Y") say `SVA` — the designer must assert them in RTL.
- [ ] Every interface: signal table, protocol, timing diagram, back-pressure, errors.
- [ ] Clock/reset section lists every domain and every crossing with its scheme.
- [ ] Performance claims backed by a calculation (buffer depths, bandwidth).
- [ ] Register map: access types, reset values, side effects, reserved-field behaviour.
- [ ] PPA REQs exist: frequency with a logic-level budget per stage, area
      budget, storage type per memory, power intent (gating, idle behaviour).
- [ ] MAS §B.4 decision table covers every PPA-setting choice (pipeline depth,
      shared vs replicated units, FSM encoding, storage type, registered
      ready/valid paths, gating), each with options, reason and parameter.
- [ ] Behaviour is in tables and numbers, not prose: every FSM has a
      state-transition table, every decode a truth table, every constant
      (bit positions, widths, reset values, flag formulas) is stated exactly.
- [ ] Blocks with datapath or FSM behaviour have a cycle-level Python
      reference model (`model/<blk>_model.py`).
- [ ] A spec derived from RTL has passed the round-trip check
      (`equiv_check.py` → `EQUIVALENT` or `BOUNDED`).
- [ ] Open questions have owners.

## Corner cases — each must have a stated answer, not an implication
For every interface, FSM and status/error flag, ask the question and point to
the REQ that answers it. A missing answer is a major finding.
- [ ] **Reset mid-operation**: outstanding requests/bursts at reset — dropped,
      completed, or undefined? What may the outside world still see?
- [ ] **Error mid-transfer**: error response in the middle of a burst/packet —
      what is retired, what is discarded, what is reported, when is it reported?
- [ ] **Overflow / drop**: what happens to a partial packet or burst that is
      dropped (framing, state release, counters)?
- [ ] **Simultaneous events**: same-cycle start+abort, set+clear, read+write to
      the same register/line, two requesters on the last credit/slot.
- [ ] **Back-pressure everywhere**: every output stalled indefinitely — what
      holds, what blocks, can anything deadlock?
- [ ] **Flags**: for every status/error/IRQ bit — what sets it, what clears it
      (W1C, read, next start, never), is it sticky across operations?
- [ ] **Ordering**: which streams are ordered, between which points, and which
      may overtake each other?
- [ ] **Limits**: zero length, maximum length, address wrap/boundary crossing,
      full and empty at the same time, counter wrap.
- [ ] **Parameters**: illegal values stop elaboration (`ASSERT_STATIC`).

## Output
Findings table: severity | spec section/REQ | question | proposed answer.
