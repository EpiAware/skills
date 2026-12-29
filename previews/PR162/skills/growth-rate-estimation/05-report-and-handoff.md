# Stage 5: Reporting and Handoff

Requires `## Stage 4` logged in `growth-rate-analysis-log.md`. Present growth-rate summaries clearly with honest uncertainty, exact time indexing, and explicit methodological caveats, completing [growth-rate-checklist.md](growth-rate-checklist.md) (`Item | Status | Location | Note`, using `✅`, `🟡`, or `❌`).

## 1. Reporting Standards
- Report `r(t)` in explicit per-day (or per-week) natural-log units with central estimates, 50% and 95% credible or confidence intervals, and `P(r(t) > 0)`.

- Report doubling or halving times `ln(2) / r(t)` only when the 95% interval for `r(t)` excludes zero; otherwise report `r(t)` and `P(r(t) > 0)` directly, following [Parag, Thompson, and Donnelly (2022)](https://doi.org/10.1111/rssa.12867).

- When converting an `r(t)` interval to doubling or halving times, map the `r(t)` quantile endpoints monotonically through `ln(2) / r(t)` rather than taking quantiles of raw per-draw doubling times, which distort near zero.

- Label the observation time axis explicitly (infection, onset, specimen, or report date) and note the lag between epidemic changes and observed counts.

- Clearly shade or annotate right-truncated dates where estimates depend on completeness adjustments `F_t` or nowcasted draws.

- When reporting converted `R(t)`, document the exact discrete generation-interval PMF, its source, whether generation-interval uncertainty was propagated, and the quasi-exponential assumption from [Wallinga and Lipsitch (2007)](https://doi.org/10.1098/rspb.2006.3754) and [Park et al. (2019)](https://doi.org/10.1016/j.epidem.2018.12.002).

## 2. Visualisations
- Follow the no-median credible-ribbon and thinned trajectory-draw convention in `rt-estimation` Stage 5 across count, `r(t)`, and `R(t)` fan plots.

- Plot observed counts against posterior predictive count ribbons on both linear and log scales.

- Plot `r(t)` over time with a horizontal reference line at `r = 0` and shaded uncertainty ribbons.

- When `R(t)` is reported, plot `R(t)` with a horizontal reference line at `R = 1` alongside a sensitivity overlay if generation-interval uncertainty is material.

## 3. Downstream Handoffs
- Export machine-readable summaries and posterior draws following `references/handoff-contracts.md`.

- Hand off to [rt-estimation](https://github.com/EpiAware/skills/tree/main/skills/rt-estimation) when rapid inflection points or long observation delays violate the quasi-exponential conversion assumption.

- Hand off retrospective growth-rate count projections to [forecast-evaluation](https://github.com/EpiAware/skills/tree/main/skills/forecast-evaluation) for proper scoring and calibration checks.

Log `## Stage 5` in `growth-rate-analysis-log.md`: completed checklist, exported summary and draw paths, and key limitations.
