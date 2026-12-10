---
stage: 5
requires:
  - forecast-analysis-log.md#stage-4
produces: forecast-analysis-log.md#stage-5
next: []
---

# Stage 5: Checklist Reporting and Downstream Handoff

Complete the auditable forecasting checklist honestly and export uncertainty-preserving forecast trajectories for downstream `forecast-evaluation`.
Read [forecasting-checklist.md](forecasting-checklist.md) and fill every row.

## Entry Gate

Confirm Stages 1 to 4 are complete in `forecast-analysis-log.md`.

## Steps

1. **Complete the auditable forecasting checklist**.
   Produce the four-column table (`Item | Status | Location | Note`) from [forecasting-checklist.md](forecasting-checklist.md) using `✅`, `🟡`, or `❌`.
   Err on `🟡` whenever an assumption is approximate, untested in retrospective backtests, or relies on fixed upstream delay PMFs.
2. **Document horizon limits and operational caveats**.
   State clearly that case-forecast reliability drops sharply past 1 to 2 weeks during turning points or regime shifts, and note whether predictions come from a single model or a median ensemble (Sherratt et al. 2023, `https://doi.org/10.7554/eLife.81916`).
   List unmodelled confounders explicitly: abrupt policy changes, variant replacement, holiday reporting closures, ascertainment shifts, or susceptible depletion.
   State explicitly that passing `F1`–`F3` verifies core projection mechanics but does not guarantee real-world turning-point accuracy.
   When presenting forecast case ribbons alongside $R_t$ or a cases-by-$R_t$ quadrant plot, follow the no-median ribbon and trajectory-draw convention in `rt-estimation` Stage 05 (or [rt-estimation](https://github.com/EpiAware/skills/tree/main/skills/rt-estimation)).
3. **Export joint trajectories and standard quantiles**.
   Export both a joint sample trajectory table and a quantile summary table with companion metadata (`origin_date`, `data_vintage_used`, `horizon_unit`, `model_version`, `forward_law`):
   - **Joint draws CSV (`forecast_draws.csv`)**: `origin_date,reference_date,horizon,draw_id,value` (plus `stratum` when stratified), preserving cross-horizon and cross-location correlation within each `draw_id`.
   - **Quantile summary CSV (`forecast_quantiles.csv`)**: `origin_date,reference_date,horizon,quantile,value` covering the shared grid `0.01, 0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99`.
   Confirm quantiles are finite, non-negative, and monotonically ordered across all origins and horizons.
4. **Hand off cleanly to `forecast-evaluation`**.
   Deliver multi-origin retrospective `forecast_draws.csv` alongside a declared model-independent truth table so `forecast-evaluation` can score both natural and `log(y + 1)` scales (Bosse et al. 2023, `https://doi.org/10.1371/journal.pcbi.1011393`).
   Ensure comparator models share strictly matched target sets for collective relative scores, averaging scores before taking ratios (Pohle, Resin, Lerch & Bracher 2026, `https://arxiv.org/abs/2612.07524`).

## Exit Gate

Append `## Stage 5` to `forecast-analysis-log.md` with the completed checklist table, limitations statement, and verified export paths.
The epidemic-forecasting workflow is complete.
