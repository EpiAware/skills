# Auditable Epidemic Forecasting Checklist

Complete this table during Stage 5 using `✅` (fully verified), `🟡` (partially verified, approximate, or caveated), or `❌` (unmet or omitted). Err on `🟡` when uncertain.

| Item                                                                                                                                               | Status | Location | Note |
|:-------------------------------------------------------------------------------------------------------------------------------------------------- |:------:|:-------- |:---- |
| Forecast target, cadence, strata, horizon grid, and baseline comparator declared before fitting                                                    |        |          |      |
| Strict prospective vintage discipline (`data_vintage_used <= origin_date`) audited in code and data                                                |        |          |      |
| Historical deconvolution or nowcasting separated explicitly from forward projection assumptions                                                    |        |          |      |
| Right-truncated recent counts handled via joint model, completeness likelihood, or full nowcast draws (no raw dip extrapolation or median plug-in) |        |          |      |
| Forward process uncertainty propagates across horizons so predictive intervals widen plausibly                                                     |        |          |      |
| Observation overdispersion modelled explicitly (Negative Binomial or justified equivalent)                                                         |        |          |      |
| Joint cross-horizon and cross-location sample trajectories preserved within each `draw_id`                                                         |        |          |      |
| Stage 3 canonical fixtures (`F1`, plus `F2`/`F3` when triggered) passed under commit-before-reveal, plus fresh-seed self-simulation                |        |          |      |
| Algorithmic and statistical scaling checked across origins `O`, horizons `H`, strata `S`, and draws `m`                                            |        |          |      |
| Prior predictive trajectory checks, convergence diagnostics, observed-scale PPCs, and multi-origin backtests completed                             |        |          |      |
| Horizon limits, turning-point caveats, and unmodelled real-world confounders documented honestly                                                   |        |          |      |
| Joint draws (`forecast_draws.csv`) and shared quantile grid (`0.01..0.99`) exported and handed off to `forecast-evaluation`                        |        |          |      |
