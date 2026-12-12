# Auditable Severity Estimation and Reporting Checklist

Copy this four-column table into `severity-analysis-log.md` during Stage 5. Mark each item `✅` (fully verified in code and output), `🟡` (partially met, approximate, or sensitivity-only), or `❌` (not met), erring on `🟡` when uncertain.

| Item                                                                                                   | Status | Location | Note |
|:------------------------------------------------------------------------------------------------------ |:------:|:-------- |:---- |
| Estimand and denominator defined along the ascertainment pyramid (CFR vs HFR vs IFR)                   |        |          |      |
| Observation cutoff `T`, epidemic phase, and right-censoring mechanism audited                          |        |          |      |
| Onset-to-death (and onset-to-recovery) delay sources and indexing (`0`-indexed lag) documented         |        |          |      |
| Competing outcomes handled without dropping right-censored cases or relying on `D/(D+R)`               |        |          |      |
| Delay uncertainty propagated (or tested via Stage 4 sensitivity if fixed PMF used)                     |        |          |      |
| Age or risk stratification audited, with partial pooling used for sparse strata                        |        |          |      |
| Time-varying severity audited (instantaneous cohort vs overall cumulative CFR)                         |        |          |      |
| Algorithmic and statistical scaling checked across `(N, T, D, G)` without funnel collapse              |        |          |      |
| Stage 3 canonical fixtures (`S1`–`S3`, `SHA256SUMS` + commit-before-reveal) and self-simulation passed |        |          |      |
| Prior-predictive checks, numerical convergence, and observed-scale visual PPCs verified                |        |          |      |
| Both crude (`D/C`, `D/(D+R)`) and delay-adjusted estimates reported with full quantile grid            |        |          |      |
| Ascertainment caveats, relative vs absolute CFR interpretation, and `severity_draws.csv` exported      |        |          |      |
