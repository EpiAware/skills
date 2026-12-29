# Forecast Evaluation Reporting Checklist

Copy this table into `evaluation-analysis-log.md` during Stage 5. Use `✅` (complete), `🟡` (partial or caveated), or `❌` (not done), erring on `🟡` whenever any caveat applies.

|                                                                                                                                            Item | Status | Location | Note |
| -----------------------------------------------------------------------------------------------------------------------------------------------:| ------:| --------:| ----:|
|                                                                            Targets, horizons, output type, and baseline declared before scoring |        |          |      |
|                                                        Prospective vintage filter (`data_vintage_used <= origin_date`) audited in code and data |        |          |      |
|                                             Model-independent evaluation truth (`truth_delay` maturity or common evaluation vintage) documented |        |          |      |
|                                Multi-angle visual criticism completed on natural and `log(y + 1)` scales against as-of-origin and matured truth |        |          |      |
|                           Canonical fixtures `E0`–`E4` (`SHA256SUMS` + commit-before-reveal) and 7 property checks passed on the scoring module |        |          |      |
|                  Joint trajectory scores (`es`, `vs`, cumulative `crps`) reported alongside marginal `crps` or `WIS` (when joint samples exist) |        |          |      |
|                                                        Scores reported on both natural and `log(y + 1)` transformed scales (never `log(score)`) |        |          |      |
|                  Relative scores computed as collective ratios of means on strictly matched targets with matched `n` and partial models flagged |        |          |      |
|               Subgroup slices defined strictly at origin or pre-specified (no realised-outcome slicing, `twcrps`/`twes` if extremes emphasised) |        |          |      |
|                        Fair estimator used when draw counts `m` differ, and paired differences block-bootstrapped over origins for model claims |        |          |      |
|                                                 Calibration reported via 50% and 90% coverage, Funk discrete bias, and Czado non-randomised PIT |        |          |      |
| Residual limitations and upstream handoff notes (`epidemic-forecasting`, `rt-estimation`, `growth-rate-estimation`, or `nowcasting`) documented |        |          |      |
