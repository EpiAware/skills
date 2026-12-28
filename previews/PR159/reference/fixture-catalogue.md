# Fixture Catalogue

This reference lists every committed static verification fixture under `skills/<domain>/assets/fixtures/`, its activation trigger, data regime, and primary negative controls. Read [Verification architecture](/explanation/verification-architecture#fixtures-overview) for the two-tier commit-before-reveal protocol, and see [Public API](/lib/public#public-api) for the Julia verification helpers.

## Linelist Data Audit (`linelist-data-audit`)

Generated deterministically in pure Julia with exact expected audit-flag counts, cleaning-ledger totals, and negative-control failure signatures.

| Fixture                          | Trigger                              | Dirty-data regime                                                                          | Primary buggy modes caught                                                               |
|:-------------------------------- |:------------------------------------ |:------------------------------------------------------------------------------------------ |:---------------------------------------------------------------------------------------- |
| `L1_date_swaps_and_amendments`   | Mandatory                            | Exact duplicates, amended vintages, impossible date orders, active unresolved cases        | Dropping all duplicated IDs, keeping early vintages, silent row deletion                 |
| `L2_heaping_and_mixed_precision` | Mixed precision, heaping, or sharing | Monday heaping, mixed UTC and offset timestamps, `k = 1` quasi-identifier cells            | Naive 10-char timestamp slicing creating negative delays, missed heaping or privacy risk |
| `L3_informative_missingness`     | Missing dates near active cutoff     | MNAR missing exposure correlated with delay and severity plus right-truncated recent cases | Silent complete-case bias, lumping right-truncated rows with missing dates               |

## Delay Distributions (`delay-distribution`)

Generated with `CensoredDistributions.jl` (`AnalyticalSolver()`).

| Fixture                     | Trigger                           | Observation regime                                                  | Primary buggy modes caught                                       |
|:--------------------------- |:--------------------------------- |:------------------------------------------------------------------- |:---------------------------------------------------------------- |
| `C1_dic_daily_short`        | Mandatory                         | Daily symmetric double interval censoring, short skewed delay       | Single censoring, `+0.5` midpoint, zero clamping, dropping zeros |
| `C2_dic_mixed_windows`      | Unequal or variable windows       | Mixed primary and secondary widths (`0.5` to `7` days) with overlap | Integer-grid assumptions, midpoint clamping, single censoring    |
| `C3_rcens_dic`              | Primary-ascertained cohort        | Daily double interval censoring with ~46% right censoring           | Dropping right-censored cases (also benchmarks drop+truncate)    |
| `C4_outbreak_trunc_partial` | Right-truncated outbreak          | Growing outbreak, 3-day secondary bins, raw unclipped `s_upper`     | Wrong `IC -> Trunc` order, no truncation, double-adjusted growth |
| `F1e_dic_tilted_primary`    | Wide exposure under fast growth   | Exponentially tilted 7-day primary window                           | Uniform within-window primary assumption                         |
| `F5_serial_interval_signed` | Negative-capable serial intervals | Signed-support daily double interval censoring                      | Dropping or clamping negative serial intervals                   |

## Growth-Rate Estimation (`growth-rate-estimation`)

Generated with `ComposableRecurrences.jl` and `CensoredDistributions.jl` using renewal-derived and NB2 second-order random-walk smoother benchmarks alongside exact 1-indexed discrete Wallinga and Lipsitch inversion.

| Fixture                            | Trigger               | Regime                                                            | Primary buggy modes caught                                   |
|:---------------------------------- |:--------------------- |:----------------------------------------------------------------- |:------------------------------------------------------------ |
| `G1_overdispersed_changing_growth` | Mandatory             | Smoothly changing `r(t)` with NB2 overdispersion                  | Raw daily log ratios, Poisson interval under-coverage        |
| `G2_realtime_truncated_growth`     | Real-time truncation  | Ongoing growth at cutoff with incomplete recent days              | Unadjusted right-truncation collapse, naive 14-day OLS       |
| `G3_wallinga_lipsitch_conversion`  | Converting `r` to `R` | Empirical non-Gamma discrete GI across `r` from `-0.10` to `0.20` | Continuous Gamma approximation, SI substitution, lag-0 shift |

## Rt Estimation (`rt-estimation`)

Generated with `ComposableRecurrences.jl` and `CensoredDistributions.jl`, calibrated across 50 seeds for generative smoothers and midpoint-centred two-step methods.

| Fixture                  | Trigger                    | Regime                                                   | Primary buggy modes caught                                       |
|:------------------------ |:-------------------------- |:-------------------------------------------------------- |:---------------------------------------------------------------- |
| `R1_step_change_delayed` | Mandatory                  | Sharp `R_t` step observed through reporting delay        | No delay, naive mean-delay shift, backward subtraction, lag-0 GI |
| `R2_realtime_truncated`  | Real-time truncation       | Ongoing growth at cutoff `T` with incomplete recent rows | Ignored truncation collapse, reversed CDF, naive `y / F` plug-in |
| `R3_overdispersed_wave`  | Count-data models          | Smooth wave with strong NB overdispersion                | Poisson overconfidence, unsmoothed `R_t`, omitted delay          |
| `R4_dayofweek_reporting` | Calendar reporting effects | 7-day multiplicative reporting profile                   | Omitted day-of-week dispersion collapse and lag-7 ACF            |

## Nowcasting (`nowcasting`)

Generated with `ComposableRecurrences.jl`, `CensoredDistributions.jl`, and `ScoringRules.jl`, calibrated across chain-ladder, GAM, and joint hazard models.

| Fixture                       | Trigger                    | Regime                                                                     | Primary buggy modes caught                                          |
|:----------------------------- |:-------------------------- |:-------------------------------------------------------------------------- |:------------------------------------------------------------------- |
| `N1_stationary_overdispersed` | Mandatory                  | Stationary double-interval-censored reporting delay with NB overdispersion | Unadjusted counts, unconditioned raw column sums, Poisson intervals |
| `N2_report_day_of_week`       | Calendar reporting effects | Report-date weekend hazard dip at Sunday cutoff                            | Stationary delay bias mistaking weekend dip for incidence drop      |
| `N3_time_varying_delay`       | Reporting speed drift      | Primary-indexed reporting slowdown                                         | Global stationary delay assumption under triangle drift             |

## Epidemic Forecasting (`epidemic-forecasting`)

Generated with `ComposableRecurrences.jl`, `CensoredDistributions.jl`, and `ScoringRules.jl` over 28-day (4-week) forecast horizons.

| Fixture                          | Trigger              | Regime                                                                    | Primary buggy modes caught                                                                    |
|:-------------------------------- |:-------------------- |:------------------------------------------------------------------------- |:--------------------------------------------------------------------------------------------- |
| `F1_turning_point_widening`      | Mandatory            | Turning point near origin `T_obs = 56` with infection-to-report delay     | Constant-growth explosion without uncertainty widening, point-plug-in under-coverage          |
| `F2_realtime_truncated_forecast` | Real-time truncation | Growing onset series at cutoff `T_obs = 49` with incomplete recent counts | Untruncated dip crash extrapolation, reversed truncation CDF, median nowcast plug-in          |
| `F3_overdispersed_horizons`      | Count-data models    | Strongly overdispersed counts over `h = 1..4` weeks                       | Poisson under-coverage across horizons, uncoupled horizon marginals degrading variogram score |

## Forecast Evaluation (`forecast-evaluation`)

Generated with `ScoringRules.jl` (`crps`, `es`, `vs`, and quantile `wis`).

| Fixture                                 | Trigger                  | Regime                                                                 | Primary buggy modes caught                                                                                      |
|:--------------------------------------- |:------------------------ |:---------------------------------------------------------------------- |:--------------------------------------------------------------------------------------------------------------- |
| `E0_unit_kernel`                        | Tier 1 mandatory         | Deterministic `4 x 5` matrix at three observation vectors              | Wrong CRPS, ES, VS, WIS normalisation, or EDF vs fair convention                                                |
| `E1_correlated_trajectories_and_scale`  | Trajectory ensembles     | Identical-marginal joint vs permuted ensembles + scale reversal        | Marginal-only scoring, `log(CRPS)` mistake, single-scale bias                                                   |
| `E2_relative_scores_and_missingness`    | Model comparison         | Multi-regime matched and partial-coverage targets                      | Mean of pointwise score ratios (`arXiv:2612.07524`), unmatched sets                                             |
| `E3_calibration_and_vintage_discipline` | Calibration and vintages | Count cells with as-of-origin vs matured truth and vintage dates       | Overconfident low-MAE models, immature truth, data-vintage leakage                                              |
| `E4_propriety`                          | Propriety verification   | Correlated 3-horizon ensemble (`true_P` vs 5 misspecified competitors) | Improper scoring rules, expected-draw MAE fooled by `point_median`, raw `coverage_90` fooled by `overdispersed` |

## Transmission Pairs (`transmission-pairs`)

Generated with `CensoredDistributions.jl` (`double_interval_censored`) and 1D characteristic-function Fourier inversion for joint generation-interval deconvolution.

| Fixture                       | Trigger                  | Regime                                                                        | Primary buggy modes caught                                          |
|:----------------------------- |:------------------------ |:----------------------------------------------------------------------------- |:------------------------------------------------------------------- |
| `P1_signed_dic_pairs`         | Mandatory                | Signed daily doubly interval-censored transmission pairs with known direction | Dropping negative SIs, onset re-ordering, naive midpoint likelihood |
| `P2_ambiguous_multi_infector` | Multi-infector clusters  | High-confidence pairs plus 2–3 candidate clusters                             | Naive nearest-onset or earliest-onset assignment                    |
| `P3_joint_gi_from_si_and_ip`  | Deriving GI from SI + IP | Linked incubation cohort and directed SI pairs                                | Substituting SI variance directly for GI variance                   |

## Severity Estimation (`severity-estimation`)

Generated with `CensoredDistributions.jl`, `ComposableRecurrences.jl`, `Distributions.jl`, and `Optim.jl` covering aggregate delay convolution, competing-risks linelist censoring, and age stratification.

| Fixture                         | Trigger                      | Regime                                                        | Primary buggy modes caught                            |
|:------------------------------- |:---------------------------- |:------------------------------------------------------------- |:----------------------------------------------------- |
| `S1_growing_outbreak_aggregate` | Mandatory aggregate baseline | Growing outbreak daily cases and deaths (`T = 45`)            | Naive cumulative `D(T)/C(T)` downward bias            |
| `S2_competing_risks_linelist`   | Primary-ascertained linelist | Competing death vs recovery with right censoring (`N = 1000`) | Upward bias in `D/(D+R)`; downward bias in `D/N`      |
| `S3_age_stratified_sparse`      | Age- or risk-stratified data | Four age strata (`0-19` to `70+`) with sparse young deaths    | Pooled age blindness and unadjusted `70+` growth bias |
