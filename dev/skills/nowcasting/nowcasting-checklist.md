# Auditable Nowcasting Checklist

Complete this table during Stage 5 using `✅` (fully verified), `🟡` (partially verified, approximate, or visual check only), or `❌` (unmet or omitted). Err on `🟡` when uncertain.

|                                                                                                                                                                               Item | Status | Location | Note |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------:| ------:| --------:| ----:|
|                                                                  Target estimand defined (reference event, report event, cutoff `T`, `max_delay_D`, within-`D` vs unbounded count) |        |          |      |
|                                                                                                                   Beyond-`D` reporting tail audited on mature rows ($t \le T - D$) |        |          |      |
|                          Reporting triangle verified 0-indexed (`delay = 0..D`, `D + 1` classes) with explicit zero-filling for $t + d \le T$ and missing future cells $t + d > T$ |        |          |      |
|                                                                                                           Negative revisions or backfill deletions checked and handling documented |        |          |      |
|                                                                            Right-truncated delay conditioning verified (no unconditioned raw column sums or naive row proportions) |        |          |      |
|                                                                              Report-date weekday or holiday dips distinguished from reference-date weekday effects and delay drift |        |          |      |
|                                                                                                              Overdispersion modelled and verified against Poisson under-dispersion |        |          |      |
| Final nowcasts conditioned on observed-to-date counts ($N_t = N_t^{\text{obs}} + N_t^{\text{miss}}$, $q_{0.05} \ge N_t^{\text{obs}}$) and small-$F_t$ / zero-count handling stated |        |          |      |
|                                                  Stage 3 canonical fixtures (`N1`, plus `N2`/`N3` if triggered) passed under commit-before-reveal, plus fresh-seed self-simulation |        |          |      |
|                                                                                                                     Algorithmic and statistical scaling checked across $(T, D, S)$ |        |          |      |
|                                                                                                          Convergence, real-data prior sensitivity, and triangle cell PPCs verified |        |          |      |
|                                                                            Retrospective evaluation handed off to `forecast-evaluation` against a simple baseline on matured truth |        |          |      |
|                                                                                                     Both unadjusted observed-to-date counts and nowcasted counts reported together |        |          |      |
|                                       Full joint posterior draws and quantile grid (`0.01..0.99`) exported with explicit out-of-scope limitations and safe `rt-estimation` handoff |        |          |      |
