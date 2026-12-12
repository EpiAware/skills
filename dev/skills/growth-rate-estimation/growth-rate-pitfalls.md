# Growth-Rate Estimation Pitfalls

This reference catalogues recurring failure modes in epidemic growth-rate estimation and `r(t)`-to-`R(t)` conversion, together with how fixtures `G1`–`G3` detect them.

## 1. Naive Log-Linear Windows and Raw Log Ratios
- Fitting ordinary least squares to `log(y_t + c)` over a fixed rolling window smears turning points, depends arbitrarily on the offset `c` near zero counts, and ignores count variance heterogeneity.

- Computing unsmoothed daily log ratios `log(y_t / y_{t-1})` explodes under negative-binomial count noise (`G1` negative control `raw_log_ratio`).

## 2. Poisson Overconfidence on Overdispersed Surveillance Counts
- Surveillance counts routinely exhibit extra-Poisson variance from superspreading, testing clusters, and reporting noise.

- Fitting a Poisson smoother produces severely under-covering 95% intervals for `r(t)` and spurious swings in `P(r(t) > 0)` (`G1` negative control `poisson_smoother`).

## 3. Real-Time Right-Truncation Collapse
- Incomplete reporting over the most recent days makes a growing outbreak look like it is declining sharply.

- Ignoring right truncation causes both naive rolling log-linear regressions and unadjusted smoothers to estimate negative recent `r(t)` during true exponential growth (`G2` negative controls).

- Dividing raw counts by completeness `y_t / F_t` before fitting inflates tail variance and breaks discrete count likelihoods; apply `F_t` inside the expected-count likelihood `mu_t * F_t` or propagate nowcast draws.

## 4. Doubling-Time Discontinuity Across Zero
- Doubling time `ln(2) / r(t)` has a pole at `r = 0`.

- Transforming the endpoints of an interval `[r_lo, r_hi]` that spans zero produces a nonsensical interval excluding `[T_lo, T_hi]` across `+-Inf`; always report `r(t)` and `P(r(t) > 0)` directly when zero lies inside the interval, as emphasised by [Parag, Thompson, and Donnelly (2022)](https://doi.org/10.1111/rssa.12867).

## 5. Wallinga and Lipsitch Conversion Pitfalls
- **Serial-interval substitution**: replacing the intrinsic generation interval with a wider-variance serial interval of the same mean inflates `E[exp(-r G)]` by convexity and biases `R(t)` downward for `r != 0`. See [Park et al. (2019)](https://doi.org/10.1016/j.epidem.2018.12.002), [Gostic et al. (2020)](https://doi.org/10.1371/journal.pcbi.1008409), and `G3` control `R_si_substitution`.

- **Continuous moment-matching on non-Gamma GIs**: plugging mean and variance into `(1 + r * var / mean)^(mean^2 / var)` ignores higher moments and diverges from the exact discrete MGF at high `r` when the empirical generation interval is non-Gamma (`G3` control `R_continuous_gamma`), per [Wallinga and Lipsitch (2007)](https://doi.org/10.1098/rspb.2006.3754).

- **Off-by-one lag-0 indexing**: indexing a daily generation-interval PMF at `l = 0..L-1` instead of `l = 1..L` shifts transmission earlier by one day and systematically underestimates `R(t)` for `r > 0` (`G3` control `R_lag0_shifted`).

- **Over-interpreting `R(t)` at sharp turning points**: the Wallinga and Lipsitch relation assumes locally exponential growth over the generation-interval window; near abrupt interventions, consult [Pellis et al. (2022)](https://doi.org/10.1111/rssa.12955) and [rt-estimation](https://github.com/EpiAware/skills/tree/main/skills/rt-estimation).
