# Stage 04: Fitting, Diagnostics, and Criticism

Fit the verified model to the user's transmission-pair or cluster dataset and criticise fit on the observed discrete scale.
Record all diagnostic metrics and sensitivity outcomes in `transmission-pairs-analysis-log.md`.

## 1. Prior Predictive and Convergence Checks

- Run prior predictive checks before conditioning on user data to confirm implied serial or generation intervals and presymptomatic fractions stay epidemiologically plausible.
- Check optimiser convergence and Hessian positive definiteness for frequentist fits, or split-`Rhat <= 1.01`, bulk and tail `ESS >= 400`, and zero divergences for MCMC fits.
- Re-fit under a second generic prior at real sample size `N` to verify prior sensitivity.

## 2. Observed-Scale Posterior Predictive Checks

- Compare simulated discrete daily doubly interval-censored serial intervals against the empirical histogram across both negative and positive lags, checking specifically the observed negative-pair proportion `P(s_lower < p_lower)`.
- For latent-time doubly interval-censored models, confirm no artificial within-day pile-up or jitter floor distorts lag 0 or lag -1 ([Martínez et al. 2020](https://doi.org/10.1056/NEJMoa2009040); [Hart et al. 2022](https://doi.org/10.7554/eLife.70767)).
- For multi-infector clusters, inspect posterior infector assignment probabilities across ambiguous clusters and verify they are not collapsing onto degenerate single candidates.

## 3. Mandatory Sensitivity Analyses

- **High-confidence pair restriction**: compare the full mixture model against high-confidence single-infector pairs only and report both point estimates and interval widths ([Charniga et al. 2024](https://doi.org/10.1371/journal.pcbi.1012520) Table 3).
- **Direction and coprimary sensitivity**: when pair direction is uncertain, compare directed-only fits against models permitting reversed or coprimary links rather than sorting by onset date.
- **Deconvolution variance check**: when deriving `GI` from `SI` plus incubation periods, confirm `SD(GI) < SD(SI)` under independent or weakly correlated incubation and infectiousness, and report sensitivity to assumed correlation ([Lehtinen, Ashcroft & Bonhoeffer 2021](https://doi.org/10.1098/rsif.2020.0756)).
- **Scaling audit**: confirm runtime and memory scale cleanly at real `N` and `K`.

## 4. Optional EpiAware Julia Packages

If the user opted into EpiAware Julia packages, consult the standalone `epiaware-packages` skill for package-specific diagnostics or extension details.

## 5. Stage 04 Exit Gate

Record convergence diagnostics, observed-scale PPCs, sensitivity comparisons, and any honest fallback when data cannot separate candidate families in `transmission-pairs-analysis-log.md`.
