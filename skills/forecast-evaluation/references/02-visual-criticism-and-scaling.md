# Stage 2 Visual Criticism, Plan Lock, and Scaling

Complete the mandatory visual criticism gate and lock the evaluation protocol before computing aggregate scores or inspecting canonical Tier 2 references.

## Mandatory Visual Criticism Gate

Read [visualisation-checklist.md](visualisation-checklist.md) and inspect forecast plots before running any aggregate scoring table.
Plot both predictive intervals/fans and sample trajectories on natural and `log(y + 1)` scales against both `y_as_of_origin` and `y_matured`.
Record every visual anomaly (excess trajectory jaggedness, underdispersion, systematic lag, or outlier origins) in `evaluation-analysis-log.md`.

## Lock Scoring Plan and Baseline

Read [scoring-guide.md](scoring-guide.md) and lock the evaluation design before inspecting aggregate results:

- Primary joint scores (`es`, `vs` at `p = 0.5` and `p = 1.0`) when joint trajectories exist, plus marginal `crps` or `wis` on both natural and `log1p` scales
- Score convention (`EDF` vs `fair`) and lower-is-better orientation
- Calibration diagnostics (`50%` and `90%` coverage, Czado non-randomised PIT histogram, and Funk et al. 2019 bias)
- Baseline model and matched-target rule for collective relative scores ("average first, then normalise")
- Paired per-target block bootstrap settings over origins (`block_len` and replicate count)

## Algorithmic and Statistical Scaling Check

Assess how the evaluation scales across origins `O`, horizons `H`, locations `L`, models `M`, and ensemble size `K` without running raw wall-clock speed benchmarks or hardware checks:

- Pairwise sample scores (`es` and `vs`) scale quadratically `O(K^2)` in ensemble draws per target vector and `O(H^2)` in target dimension for `vs`.
- Marginal scores (`crps` via sorting or `wis` over quantiles) scale `O(K log K)` or linearly in quantile levels per target.
- Statistical power for collective relative scores and origin-block bootstrap depends on the effective number of independent origins `O` and matched-target overlap across models `M`, not raw row counts across correlated horizons `H`.

## Fixture Selection

Select all applicable scenarios from `assets/fixtures/data/`:

- `E0` (Tier 1 exact parity across 3 observation vectors on natural and `log1p` scales)
- `E1` (trajectory correlation separation and natural-vs-`log1p` scale reversal)
- `E2` (collective relative scores vs pointwise ratio trap, unmatched targets, and origin-block bootstrap)
- `E3` (coverage, Czado PIT, Funk bias, and vintage reversal)

## Stage 2 Exit Gate

Append a `## Stage 2: Visual Criticism, Plan Lock, and Scaling` entry to `evaluation-analysis-log.md` before opening Stage 3.
