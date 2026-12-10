# Stage 4: Fitting and Criticism

Fit the verified model to the real surveillance series and audit calibration, smoothness, and sensitivity before interpreting trends.
Record every diagnostic result and model revision in `growth-rate-analysis-log.md`.

## 1. Prior Predictive and Convergence Checks

- Run prior predictive checks on `sigma_r` and `phi` to confirm implied daily growth rates and count ranges are epidemiologically plausible before conditioning on data.
- For MCMC or variational inference, inspect R-hat, bulk and tail ESS, divergences, and energy diagnostics; for Laplace or penalised-likelihood smoothers, check Hessian positive-definiteness and hyperparameter boundary behaviour.
- Inspect posterior shrinkage on `sigma_r` to verify that smoothness is informed by data rather than pinned to an arbitrary penalty.

## 2. Posterior Predictive and Residual Audits

- Compare posterior predictive count intervals against observed daily or weekly counts across the full series and especially the final 14 days.
- Inspect standardised Pearson or randomised quantile residuals for autocorrelation at lag 1 and lag 7.
- If lag-7 residual autocorrelation persists, add or refine day-of-week reporting multipliers and refit.
- If empirical variance still exceeds predictive intervals, switch from Poisson to NB2 or allow time-varying dispersion.

## 3. Sensitivity and Edge-Effect Checks

- Compare right-edge `r(t)` estimates under alternative smoothing priors and under sensitivity perturbations of recent completeness `F_t`.
- Where growth rate is converted to `R(t)`, compare exact discrete Wallinga and Lipsitch inversion against full renewal estimates when `r(t)` changes rapidly across a generation interval, as warned by [Gostic et al. (2020)](https://doi.org/10.1371/journal.pcbi.1008409) and [Pellis et al. (2022)](https://doi.org/10.1111/rssa.12955).
- Check whether substituting a serial interval or shifting the generation interval by one day alters policy thresholds such as `P(r(t) > 0)` or `P(R(t) > 1)`.

## 4. Optional EpiAware Cross-Check

- If the user has opted into EpiAware Julia packages, consult `epiaware-packages` for an optional independent cross-check using compositional latent growth or renewal models.
- Never force a language or package switch if the user's verified estimator passes all Stage 4 diagnostics.
