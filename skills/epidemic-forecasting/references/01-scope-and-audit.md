---
stage: 1
requires: []
produces: forecast-analysis-log.md#stage-1
next: references/02-specification-and-scaling.md
---

# Stage 1: Scope, Data Audit, and Vintage Discipline

Lock the probabilistic forecast targets, horizon limits, and origin-vintage boundary before writing model code.
Read [forecasting-pitfalls.md](forecasting-pitfalls.md) alongside this stage.

## Steps

1. **Define the forecast target and representation**.
   Record the observed stream (report date, symptom onset, hospital admissions, or deaths), aggregation cadence (daily or weekly), spatial or demographic strata, and horizon grid (`h = 1..H`, typically 1 to 4 weeks).
   Declare whether outputs are joint cross-horizon and cross-location sample trajectories (preferred) or marginal quantiles only.
   Probabilistic targets must be judged jointly on calibration, sharpness, and bias rather than point error alone (Funk et al. 2019, `https://doi.org/10.1371/journal.pcbi.1006785`).
2. **Enforce strict prospective vintage discipline**.
   Record the exact forecast origin date `origin_date` and confirm every input observation satisfies `data_vintage_used <= origin_date`.
   Audit data-filtering scripts for silent look-ahead leakage from later reporting revisions, updated covariate series, or retrospectively smoothed counts.
3. **Audit right-edge completeness and observation delays**.
   Check whether recent reference-date counts are right-truncated near `origin_date`.
   If reporting is incomplete, plan to handle right truncation jointly or via upstream `nowcasting` posterior draws (never extrapolate incomplete recent counts directly).
   Record any infection-to-observation or reporting delay inputs from `delay-distribution` Stage 05.
4. **Declare horizon limits and baseline comparators**.
   Individual mechanistic and statistical models lose skill rapidly past 2 to 4 weeks around turning points, while multi-model ensembles consistently outperform single models (Cramer et al. 2022, `https://doi.org/10.1073/pnas.2113561119`).
   Declare at least one simple baseline comparator (such as a last-observation flat persistence or damped-trend baseline) and state whether an ensemble combination is planned.

## Exit Gate

Append `## Stage 1` to `forecast-analysis-log.md` with target schema, horizon grid, origin-vintage audit, right-edge completeness status, and comparator plan.
Proceed to [02-specification-and-scaling.md](02-specification-and-scaling.md).
