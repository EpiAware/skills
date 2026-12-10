# [Epidemic Forecasting](@id skill-epidemic-forecasting)

The `epidemic-forecasting` skill guides multi-horizon probabilistic forecasting of epidemiological counts in any language or model class.
It separates historical state estimation from forward projection dynamics and preserves joint trajectory samples for downstream evaluation.

## Methodological Grounding

The workflow builds on real-time forecasting practice across renewal, state-space, time-series, and ensemble methods (Funk et al. 2019; Abbott et al. 2020; Cramer et al. 2022; Sherratt et al. 2023; Meakin et al. 2022).

- **Stage 1 (Scope and vintage discipline)** locks target streams, horizon grids, origin-vintage rules (`data_vintage_used <= origin_date`), right-edge completeness, and baseline comparators.
- **Stage 2 (Specification and scaling)** separates historical deconvolution or nowcasting from forward `R_t` or growth laws, models count overdispersion, preserves joint trajectory draws, and checks scaling in origins `O`, horizons `H`, strata `S`, and draws `m`.
- **Stage 3 (Canonical verification)** checks deterministic renewal and delay projection operators on off-truth trajectories (Tier 1) and verifies multi-horizon probabilistic forecasts across fixtures `F1`–`F3` (Tier 2).
- **Stage 4 (Fitting and backtesting)** audits prior predictive trajectories, convergence, observed-scale predictive checks, structural sensitivities, and vintage-locked multi-origin backtests.
- **Stage 5 (Reporting and handoff)** completes the forecasting checklist and hands joint draw trajectories and standard quantiles to `forecast-evaluation`.

## Key Pitfalls Guarded

- Extrapolating constant pre-origin growth indefinitely without horizon uncertainty widening.
- Forecasting an artificial crash by extrapolating incomplete right-truncated recent counts or plugging in a nowcast point median.
- Using Poisson observation noise on overdispersed surveillance counts across 1 to 4 week horizons.
- Exporting marginal quantiles only or shuffling draw indices across horizons, breaking trajectory covariance.
- Leaking post-origin revisions into retrospective backtests or ignoring single-model tail blow-ups.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for implementation or an optional cross-check, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
