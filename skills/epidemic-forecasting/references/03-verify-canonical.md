---
stage: 3
requires:
  - forecast-analysis-log.md#stage-2
produces: forecast-analysis-log.md#stage-3
next: references/04-fit-and-diagnose.md
---

# Stage 3: Canonical Fixture Verification

Verify the isolated forecasting module on committed static fixtures (`F1`–`F3`) and a fresh self-simulation before fitting real surveillance data.
Never open `assets/fixtures/reference/tier2/` until blind Stage 3 forecasts are committed in git.

## Entry Gate

Confirm `forecast-analysis-log.md` contains `## Stage 2` with the locked fixtures, generic priors, and forecasting module path.
Run `shasum -a 256 -c SHA256SUMS` inside `skills/epidemic-forecasting/assets/fixtures/` and verify the manifest digest matches `SKILL.md`.

## Steps

1. **Enforce module identity and zero-leakage loading**.
   Import the exact forecasting module used in Stage 4 and record its path and `git rev-parse HEAD` SHA in `forecast-analysis-log.md`.
   Load fixture CSVs and `data/manifest.json` strictly by path with zero hardcoded numeric literals or per-fixture branches.
2. **Run Tier 1 off-truth deterministic projection checks (likelihood-exposing renewal models)**.
   Read `reference/tier1/<id>.json` and evaluate the deterministic mean recursion (`I_t`, `mu_t` across `1..(T_obs + H)`) and observed-window `delta_loglik` at the three off-truth trajectories `a`, `b`, and `c`.
   Confirm binding `delta_loglik` matches within `rtol <= 1e-4` (or `atol <= 1e-3`).
   Purely statistical time-series or non-generative models skip Tier 1 and record why in `forecast-analysis-log.md`.
3. **Run blind Tier 2 forecasts and commit before reveal**.
   Fit the unmodified module to each locked `data/<id>.csv` (`1..T_obs`) and generate 28-day (4-week) joint forecast trajectories.
   For Bayesian models on `F1`, verify data dominance by shifting the location prior by `+0.5` on the log scale and checking that posterior median shifts stay small relative to posterior SD.
   Record weekly medians, 90% interval widths, `width_ratio_w4_over_w1`, convergence diagnostics, and script paths in `forecast-analysis-log.md`, then run `git commit`.
4. **Reveal and grade against `reference/tier2/<id>.json`**.
   Check `weekly_log1p_crps`, `cov90_weekly`, `cov90_daily` (`F3`), and horizon uncertainty widening (`width_ratio_w4_over_w1 >= 1.5` on `F1`) against `hard_criteria`.
   Confirm your model beats (`< 1.0` collective relative score) the pre-computed `constant_r_continuation` baseline across `F1`–`F3` on matched targets.
   If any fixture fails, compare against `negative_controls` to isolate the bug (constant-growth explosion, untruncated dip collapse, Poisson under-coverage, or uncoupled horizon draws), fix the module, and re-run.
5. **Run held-out self-simulation recovery**.
   Simulate a fresh multi-horizon epidemic series from your full target model (including any extra strata, covariates, or seasonality) using a new seed and verify calibrated interval coverage and proper horizon widening.

## Exit Gate

Append `## Stage 3` to `forecast-analysis-log.md` with checksum verification, commit SHA of the blind run, Tier 1 and Tier 2 results, and self-simulation summary.
Proceed to [04-fit-and-diagnose.md](04-fit-and-diagnose.md).
