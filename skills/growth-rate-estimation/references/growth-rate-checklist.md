# Growth-Rate Reporting Checklist

Complete every applicable item before closing Stage 5 and record pass or N/A status in `growth-rate-analysis-log.md`.

## Data and Time Axis

- [ ] Stated the exact date index (infection, symptom onset, specimen collection, hospitalisation, or report date) and time step (daily or weekly).
- [ ] Documented any right-truncation window and whether counts were adjusted via completeness `F_t`, nowcast posterior draws, or an explicit cutoff.
- [ ] Checked for day-of-week reporting cycles, testing changes, and missing dates.

## Model and Verification

- [ ] Specified the latent growth-rate smoother, smoothness prior, and observation likelihood (NB2 default unless Poisson dispersion verified).
- [ ] Verified fixture `SHA256SUMS` and passed Tier 1 checks plus mandatory `G1` (and `G2`/`G3` where triggered) before fitting real data.
- [ ] Reported convergence, Hessian or MCMC diagnostics, posterior predictive count checks, and lag-1 / lag-7 residual checks.
- [ ] Checked right-edge sensitivity to smoothing priors and completeness perturbations.

## Reporting and Conversion

- [ ] Reported `r(t)` with explicit per-day or per-week natural-log units, 50% and 95% intervals, and `P(r(t) > 0)`.
- [ ] Reported doubling or halving time only where the 95% interval for `r(t)` excludes zero.
- [ ] Where converting to `R(t)`, used exact 1-indexed discrete Wallinga and Lipsitch inversion `1 / sum_{l=1..L} g_l exp(-r * l)`, cited the generation-interval source, avoided unacknowledged serial-interval substitution, and propagated uncertainty.
- [ ] Flagged turning points where rapid changes in `r(t)` challenge the locally exponential conversion assumption and noted whether `rt-estimation` is warranted.
