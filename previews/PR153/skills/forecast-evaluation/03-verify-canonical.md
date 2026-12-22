# Stage 3: Canonical Verification

Prerequisite: `## Stage 1` and `## Stage 2` in `evaluation-analysis-log.md`. Read [../assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/forecast-evaluation/assets/fixtures/README.md) and [scoring-guide.md](scoring-guide.md), run `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/`, and never open `assets/fixtures/reference/tier2/` before committing Step 2.

## Steps
1. **Enforce module identity and run Tier 1 (`E0_unit_kernel`).** Verify the exact scoring module used in Stage 4, recording its path and git SHA, and read all CSVs and JSONs by path with zero inline literals. Score `data/E0_unit_kernel.csv` at all three observation vectors (`y_a`, `y_b`, `y_c`) from `reference/tier1/E0_unit_kernel.json`. Match `crps`, `es`, `vs(p = 0.5)`, cumulative-sum `crps`, `log1p`-transformed scores, and 5-quantile `WIS` within `atol <= 1e-6` (`rtol <= 1e-6`) under your declared EDF or fair convention.

2. **Run blind Tier 2 (`E1`, `E2`, `E3`, `E4`) and commit before reveal.** Run the unmodified module on `data/E1_*.csv`, `data/E2_*.csv`, `data/E3_*.csv`, and `data/E4_*.csv`. Append all computed scores, collective relative scores, matched counts `n`, coverage, Funk bias, Czado non-randomised PIT bins, propriety rankings, and vintage rejections to `evaluation-analysis-log.md`, then run `git commit`.

3. **Reveal `assets/fixtures/reference/tier2/` and grade.** Compare committed outputs against `reference/tier2/*.json` within `rtol <= 1e-4`, coverage within `3/64` across Hyndman–Fan quantile types (exact at type 7), and Czado PIT bins within `atol <= 1e-4`. Confirm `E1` ties marginal `crps` for `joint` vs `indep` (`< 1e-10`), separates `joint < indep` on `es`, `vs`, and cumulative `crps` on both scales, and reverses `large_tuned` vs `joint` between natural and `log1p` scales. Confirm `E2` ranks `model_better < baseline < model_partial` via matched collective relative WIS without pointwise-ratio or unmatched-ratio bugs. Confirm `E3` rejects `leaked` (`data_vintage_used > origin_date`), scores on `observed_matured`, and flags `overconfident` and `unadjusted`. Confirm `E4` ranks `true_P` strictly first on `crps`, `wis`, `es`, and `vs(p = 0.5)` (tying `corr_broken` on univariate marginals only) while noting that improper expected-draw MAE (`mean_draw_mae`, CRPS without its spread term) prefers `point_median` and raw `coverage_90` prefers `overdispersed`. Never edit fixtures, widen tolerances, or drop a canonical check.

4. **Run seven property checks on the user's real forecast object.**
    - Permute sample indices independently within each horizon: marginal `crps` changes by `0`, while `es` and `vs` change.

    - Confirm `es` with `d = 1` equals `crps`.

    - Confirm `crps` of a point mass at `x` equals `|x - y|`.

    - Confirm `vs(X + c, y + c) == vs(X, y)` while `es(X + c, y)` changes.

    - Confirm equally spaced `WIS` with normalisation `(K + 0.5)^(-1)` and median weight `0.5` approaches `crps` as `K` increases.

    - Confirm the collective relative score of the baseline against itself equals `1.0`.

    - Run a fresh-seed propriety check by simulating draws from a known correlated multivariate Normal target and confirming your scoring module ranks the true distribution ahead of shifted, underdispersed, overdispersed, point-median, and correlation-broken competitors on `crps`, `wis`, `es`, and `vs`.

Log `## Stage 3` in `evaluation-analysis-log.md` with checksum output, module path, git SHA, blind-commit hash, Tier 1 and Tier 2 results, and property checks, then open [04-score-and-compare.md](04-score-and-compare.md).
