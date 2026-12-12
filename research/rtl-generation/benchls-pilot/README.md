# RTL-BenchLS spec round-trip pilot (10–12/12/2026)

Question: does a structured spec (spec rule 11: tables, exact constants, Python model) make LLM-regenerated RTL more exact than a prose spec?

Answer: not with Opus 5.5. Both formats regenerated 70 of the 72 designs the checker could decide in both arms. The difference is checker limits, not spec format.

## Method

1. Pick designs from RTL-BenchLS ([arXiv 2606.08976](https://arxiv.org/abs/2606.08976)), balanced by size (50–99, 100–199, 200+ lines), type (combinational / sequential) and source group (S1–S5).
2. For each design, the model reads the original RTL and writes two specs:
   - **A:** prose spec.
   - **B:** structured spec per `hw-spec-docs` rule 11.
3. A fresh model instance sees only the spec and regenerates the RTL (`regen/A`, `regen/B`).
4. `equiv_check.py` (hw-flow) proves the regenerated RTL against the original, with a 180 s timeout.
5. A pass is EQUIVALENT, or BOUNDED with no counterexample.

## Results

| Run | Designs | A (prose) | B (structured) |
|---|---|---|---|
| Pilot 1 | 11 | 10/11 | 10/11 |
| Pilot 2 | 10 | 10/10 | 10/10 |
| Large run | 100 | 70/100 | 72/100 |
| Large run, decided in both arms | 72 | 70/72 | 70/72 |

Large run verdicts:

| Verdict | A | B |
|---|---|---|
| EQUIVALENT | 54 | 51 |
| BOUNDED | 16 | 21 |
| TIMEOUT | 27 | 23 |
| NOT_EQUIVALENT | 2 | 4 |
| ERROR | 1 | 1 |

- Most failures are TIMEOUT on large sequential designs and multipliers, where the SAT check does not finish in 180 s.
- `selfcheck.json` checks each original against itself. It shows which designs the checker can decide at all.
- Breakdown by size, type and source is in `big100/scoreA.txt` and `big100/scoreB.txt`.

## Layout

```
pilot/  pilot2/  big100/
  manifest.json        designs: id, top, type, source group, lines, files
  spec/A/<id>.md       prose spec
  spec/B/<id>.md       structured spec (rule 11)
  regen/A/<id>.v       RTL regenerated from spec A
  regen/B/<id>.v       RTL regenerated from spec B
  score*.txt           per-arm verdict summary
big100/
  scores_A.json, scores_B.json   per-design verdicts
  manifest_all.json              candidate pool the 100 were drawn from
  selfcheck.json                 original-vs-original checker results
tools/
  partial_restore.py   download selected RTL-BenchLS shards from Hugging Face
  score_small.py       score a pilot (sequential)
  score_big.py         score a run (8 jobs in parallel)
  selfcheck.py         check each original against itself
```

## Not included: the original designs

The `orig/` folders are left out. The designs come from open-source projects (NVDLA, OpenC910, picorv32 and others) that keep their own licenses, and this folder is public.

To re-score, restore the originals to `<run>/orig/<id>/`:

1. Clone RTL-BenchLS from GitHub (hkust-zhiyao).
2. Download the shards with `partial_restore.py`:

```
python3 tools/partial_restore.py <RTL-BenchLS clone> task-payloads,inputs,assets
```

3. Copy each design listed in `manifest.json` (its `files`) into `<run>/orig/<id>/`.
4. Score the run:

```
python3 tools/score_big.py big100 A B
```

The scripts look for `equiv_check.py` under `~/.claude/skills/hw-flow/scripts/`. Set `EQUIV_CHECK` to point elsewhere.

## License

- Specs, regenerated RTL and scores: model output from this pilot.
- Design metadata in the manifests: RTL-BenchLS, CC BY 4.0.
