# Stage 3 Canonical Verification (Commit Before Reveal)

Verify the user's scoring, calibration, and relative-scoring implementation in isolation against `assets/fixtures/` before evaluating real forecasts.

## Integrity Check

Run `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` and confirm every fixture file passes with zero mismatches.
Record the tested scoring module path, git SHA, and SHA-256 verification pass in `evaluation-analysis-log.md`.

## Tier 1 Exact Verification (`E0`)

Compute `es` (EDF and fair), `vs` (`p = 0.5` and `p = 1.0`), per-horizon `crps` (EDF and fair), and `wis` on both `natural` and `log1p` scales for all three `E0` observation vectors in `assets/fixtures/data/E0_observations.csv`.
Compare outputs against `assets/fixtures/reference/tier1/E0_tier1_reference.json` and confirm exact agreement within floating-point tolerance (`1e-6`).

## Held-Out Property Self-Checks

Verify all five algebraic invariants in code on held-out test inputs:

1. `ES(d = 1) == CRPS` for both EDF and fair conventions.
2. Point-mass ensemble `CRPS(fill(c, m), y) == abs(y - c)`.
3. Variogram shift invariance `VS(X .+ shift, y .+ shift) == VS(X, y)`.
4. `WIS` normalisation `WIS(q_levels, q_vals, y) == 2 * mean(quantile_score)`.
5. Baseline self-ratio `collective_relative_score(baseline, baseline) == 1.0`.

## Blind Commit-Before-Reveal Tier 2 (`E1`, `E2`, `E3`)

Run your scoring and calibration code on `assets/fixtures/data/E1*`, `E2*`, and `E3*` without reading `assets/fixtures/reference/tier2/`.
Commit your blind numerical outputs and model rankings to `evaluation-analysis-log.md` first.
Only after committing those blind results, inspect `assets/fixtures/reference/tier2/E1_reference.json`, `E2_reference.json`, and `E3_reference.json` and verify:

- `E1a`: `model_correlated` and `model_independent` have identical marginal `crps` while `es` and `vs` strictly prefer `model_correlated`.
- `E1b`: `model_nat_winner` wins on natural `crps` while `model_log_winner` wins on `log1p` `crps`.
- `E2`: `model_ratio_trap` shows a buggy pointwise ratio average below `1` yet a collective relative score above `1`; `model_partial` reverses when switching from unmatched to matched targets; paired origin-block bootstrap CIs match `E2_reference.json`.
- `E3`: `model_underdispersed` exhibits low `90%` coverage and a U-shaped Czado PIT; `model_biased_high` exhibits positive Funk bias and left-heavy PIT; `E3_vintage` reverses model rankings between `y_as_of_origin` and `y_matured`.

## Stage 3 Exit Gate

Append the complete Tier 1, property-check, blind Tier 2, and post-reveal audit results to `evaluation-analysis-log.md` before opening Stage 4.
