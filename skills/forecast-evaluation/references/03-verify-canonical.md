---
stage: 3
requires: evaluation-analysis-log.md#stage-2
produces: evaluation-analysis-log.md#stage-3
next: references/04-score-and-compare.md
---

# Stage 3: Canonical Verification

Verify your scoring and aggregation code against static committed fixtures (`E0`–`E3`) before scoring real forecasts.
Read [assets/fixtures/README.md](../assets/fixtures/README.md) for file schemas and [references/scoring-guide.md](scoring-guide.md) for exact definitions.
Run everything in the user's own language and test runner with zero Julia or Python dependency.

## Entry Gate

Confirm Stages 1 and 2 are logged in `evaluation-analysis-log.md`.
Run `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` and record the pass result.

## Anti-Reward-Hacking Rules

1. Read fixture CSVs and reference JSONs strictly by file path with no inline numeric literals.
2. Verify the exact scoring module used in Stage 4, logging its file path and git SHA in `evaluation-analysis-log.md`.
3. Never open `assets/fixtures/reference/tier2/` until blind outputs on `E1`–`E3` are written and committed in git.
4. Never edit fixture files, widen tolerances, or drop a canonical check.

## Steps

1. **Tier 1 (`E0_unit_kernel`).**
   Score `data/E0_unit_kernel.csv` at all three observation vectors (`y_a`, `y_b`, `y_c`) from `reference/tier1/E0_unit_kernel.json`.
   Match `crps`, `es`, `vs(p = 0.5)`, cumulative-sum `crps`, `log1p`-transformed scores, and 5-quantile `WIS` within `atol <= 1e-6` (`rtol <= 1e-6`) under your declared EDF or fair convention.
   Note that EDF vs fair applies to `crps` and `es` only, as `vs` and `WIS` have no split.
2. **Tier 2 (`E1`, `E2`, `E3`, commit before reveal).**
   Run your unmodified module on `data/E1_*.csv`, `data/E2_*.csv`, and `data/E3_*.csv`.
   Append all computed scores, collective relative scores, matched counts `n`, coverage, Funk bias, Czado non-randomised PIT bins, and vintage rejections to `evaluation-analysis-log.md`, then run `git commit`.
3. **Reveal and check.**
   Compare committed outputs against `reference/tier2/*.json` within `rtol <= 1e-4`.
   Check coverage within `3/64` across Hyndman–Fan quantile types (exact at type 7) and Czado PIT bins within `atol <= 1e-4`.
   Verify that `E1` ties marginal `crps` for `joint` vs `indep` (`< 1e-10`), separates `joint < indep` on `es`, `vs`, and cumulative `crps` on both scales, and reverses `large_tuned` vs `joint` between natural and `log1p` scales.
   Verify that `E2` ranks `model_better < baseline < model_partial` via matched collective relative WIS while avoiding pointwise-ratio and unmatched-ratio bugs.
   Verify that `E3` rejects `leaked` (`data_vintage_used > origin_date`), scores on `observed_matured`, and flags `overconfident` and `unadjusted`.
4. **Un-peekable property checks on the user's own forecasts.**
   Run six checks on the user's real forecast object:
   - Permute sample indices independently within each horizon (fresh seed): marginal `crps` changes by `0`, while `es` and `vs` change.
   - Check `es` with `d = 1` equals `crps`.
   - Check `crps` of a point mass at `x` equals `|x - y|`.
   - Check `vs(X + c, y + c) == vs(X, y)` while `es(X + c, y)` changes.
   - Check `WIS` with normalisation `(K + 0.5)^(-1)` and median weight `0.5` approaches `crps` as `K` increases on equally spaced quantile levels `tau_j = j / (2K + 2)` (standard hub levels do not converge to `crps`).
   - Check the collective relative score of the baseline against itself equals `1.0`.
   - Enforce an "earn your complexity" check against any user-chosen baseline in any language.
   - When no baseline is specified, default to closed-form conjugate Gamma–Poisson or Negative-Binomial (nowcasting and `R_t`) or constant-`R_tau` state-continuation (forecasting).

## Exit Gate

Log all Tier 1, Tier 2, and property-check pass results in `evaluation-analysis-log.md`.
Proceed to [references/04-score-and-compare.md](04-score-and-compare.md).
