# Stage 4: Fitting, Diagnostics, and Sensitivity Analysis

Requires `## Stage 3` logged in `severity-analysis-log.md`.
Fit the verified severity model to the real dataset and criticise both fit and structural assumptions thoroughly.

## Steps

1. **Run prior-predictive checks**.
   Simulate deaths or competing-outcome counts from the prior before conditioning on observed outcomes.
   Verify that implied prior CFR, HFR, or IFR intervals span plausible biological ranges without forcing extreme probability mass near `0` or `1` on sparse strata.
2. **Fit and verify numerical convergence**.
   For MCMC fits, check `split-Rhat <= 1.01`, bulk and tail effective sample size (`ESS >= 400`), zero divergences, and trace plots across chains.
   For optimisation fits, check gradient norm near zero, positive-definite Hessian, and convergence from at least two distinct starting points.
3. **Run observed-scale visual posterior predictive checks (PPCs)**.
   On aggregate series, plot observed daily and cumulative deaths against posterior predictive ribbons following the no-median ribbon and trajectory-draw convention in `rt-estimation` Stage 5 and check overdispersion residuals.
   On linelist data, overlay empirical Aalen–Johansen cumulative incidence curves for death and recovery against model-predicted cumulative incidence functions across follow-up time.
   On stratified data, inspect stratum-level observed versus predicted deaths and shrinkage on sparse strata.
4. **Run delay and ascertainment sensitivity analyses**.
   Propagate onset-to-death and onset-to-recovery delay uncertainty (or compare against perturbed delay mean and dispersion when only point PMFs exist).
   Compare constant-ascertainment relative CFRs across subgroups with explicit ascertainment-pyramid scenarios separating CFR, HFR, and IFR.
   Check scaling behaviour across `(N, T, D, G)` and confirm sparse strata do not trigger funnel divergences.

Log `## Stage 4` in `severity-analysis-log.md`: prior-predictive summary, convergence table, visual PPC findings, and delay and ascertainment sensitivity results.
