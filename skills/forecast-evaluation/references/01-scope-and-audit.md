# Stage 1: Scope, Targets, and Vintage Discipline

Define what is being evaluated and lock the truth standard before viewing any scores.

## Steps

1. Record the prediction targets, horizons (negative for nowcasts, zero for the reference period, positive for forecasts, plus cumulative or spatial sums), and forecast representation (joint sample trajectories, marginal draws, quantiles, or parametric densities).
2. List the evaluation dimensions: forecast origins, horizons, locations or strata, and origin-defined activity regimes.
3. Choose the baseline comparator model and confirm that relative comparisons will use strictly matched target sets.
4. Enforce strict prospective vintage discipline (`data_vintage_used <= origin_date`).
   Audit the data-filtering code as well as vintage metadata, because real look-ahead leakage is usually unlabelled.
5. Lock a model-independent evaluation truth target to preserve propriety.
   Permit only matured counts after a declared `truth_delay` (such as 98% completeness or a fixed 40-day horizon), or a common model-independent count at a declared later evaluation vintage.
   Do not score against interim counts mapped through each model's own delay distribution, because a model can claim slower reporting to improve its score.
6. Declare the scoring-rule convention upfront: *empirical distribution function* (EDF, `1/m^2`) or fair (`1/(m(m - 1))`) for `CRPS` and `ES`.
   Mandate the fair estimator whenever compared models carry different draw counts `m`.

Log `## Stage 1` in `evaluation-analysis-log.md` with targets, representation, dimensions, baseline, vintage check, truth cutoff rule, and estimator convention, then open [02-visual-criticism.md](02-visual-criticism.md).
