---
stage: 4
requires:
  - forecast-analysis-log.md#stage-3
produces: forecast-analysis-log.md#stage-4
next: references/05-report-and-handoff.md
---

# Stage 4: Fitting, Diagnostics, and Retrospective Backtesting

Fit the verified forecasting model to real surveillance data, inspect predictive trajectories visually, and run vintage-locked retrospective backtests.
If the user agrees to an optional implementation cross-check on real data, compare forecasts against an EpiAware Julia implementation via the `epiaware-packages` skill (or [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Entry Gate

Confirm `## Stage 3` passed all locked fixtures and self-simulation checks in `forecast-analysis-log.md`.

## Steps

1. **Run prior predictive trajectory checks**.
   Simulate forward trajectories from the prior over `h = 1..H` before conditioning on data.
   Reject priors that routinely produce astronomical blow-ups or instant extinction before the data ever enter.
2. **Fit and verify convergence and stability**.
   Audit sampler or optimiser convergence (`Rhat`, bulk and tail ESS, zero unresolved divergences, or positive-definite Hessian) on the real data.
   Confirm historical observation fits match observed counts on both natural and `log(y + 1)` scales via observed-scale visual posterior predictive checks.
3. **Inspect horizon calibration, sharpness, and bias**.
   Plot forecast fans on natural and `log(y + 1)` scales following the no-median credible-ribbon and thinned trajectory-draw convention in `rt-estimation` Stage 05 to verify temporal coherence and plausible uncertainty widening across horizons.
   Omit trajectory draws only for quantile-only hub submissions where sample paths are unavailable.
   Run retrospective backtests across multiple historical origins enforcing `data_vintage_used <= origin_date` strictly, and inspect horizon-by-horizon calibration, sharpness, and bias (Funk et al. 2019, `https://doi.org/10.1371/journal.pcbi.1006785`).
4. **Run structural sensitivity checks**.
   Test sensitivity to the forward damping assumption (e.g. damped AR(1) versus RW1), right-edge truncation handling, and observation dispersion family.
   Confirm scaling behaviour across origins `O`, horizons `H`, strata `S`, and draw count `m` remains tractable without dropping trajectory coupling.
   Hand retrospective multi-origin forecast draws to the standalone `forecast-evaluation` skill for formal proper scoring and baseline comparisons.

## Exit Gate

Append `## Stage 4` to `forecast-analysis-log.md` with prior check findings, convergence diagnostics, visual PPC notes, sensitivity summaries, and backtest origin inventory.
Proceed to [05-report-and-handoff.md](05-report-and-handoff.md).
