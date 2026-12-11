# Delay Modelling Pitfalls

Concrete failure modes observed across epidemiological delay analyses and canonical test suites.

## 1. Parameter Conversion Traps

- **Gamma scale versus rate**: Always record whether the second parameter is `scale` ($\theta$, mean $= \alpha \theta$) or `rate` ($\beta = 1/\theta$, mean $= \alpha / \beta$).
- `meanlog` ($\mu$) and `sdlog` ($\sigma$) of a LogNormal distribution are not $\log(\text{mean})$ and $\log(\text{sd})$.
  The natural mean is $\exp(\mu + \sigma^2/2)$ and the variance is $(\exp(\sigma^2) - 1)\exp(2\mu + \sigma^2)$.
- **Cross-family comparison**: Parameterise candidate families on a shared natural scale (e.g. log-mean and log-shape/CV) when calibrating matched prior-predictive distributions.

## 2. Operation Ordering and Partial Final Bins

- **Correct order**: Primary censoring first, then truncation at $D_i = T - P_{L,i}$, then secondary interval censoring (`primary -> truncate -> secondary bin`).
- **Partial final bins**: Always clip the secondary upper bound to `min(s_upper, obs_cutoff)`.
  Interval-censoring before truncating leaves unclipped mass in partial final bins (`1.3x–2.1x` too large on `C4`) or yields improper PMFs summing above `1.0`.

## 3. Overlapping-Window Latent Jacobian

- In latent-variable MCMC with overlapping windows ($S_L < P_U$), drawing latent secondary time $t_S$ on $[\max(S_L, t_P), S_U]$ gives a per-draw window width $w_{\text{eff}}(t_P) = S_U - \max(S_L, t_P)$.
- Include the log-Jacobian $\log(S_U - \max(S_L, t_P))$, sample $t_S$ unconstrained on $[S_L, S_U]$ subject to $t_P < t_S$, or marginalise primary-event times directly ([primarycensored](https://doi.org/10.5281/zenodo.13632838)).
  Omitting this Jacobian biases the estimated dispersion upward.

## 4. Priors, Small Samples, and Tail Instability

- **Small-$N$ prior sensitivity**: Passing Stage 3 fixtures on large simulated cohorts does not guarantee prior insensitivity on a real outbreak with $N \approx 20\text{--}50$.
  Always rerun a shifted-prior check at the real sample size.
- Heavy-tailed three-parameter families (such as Student-$t$ or generalised Gamma) often suffer tail ESS collapse on small linelists.
  Prefer two-parameter families unless sample size and PPCs support extra tail parameters.
- When $w_P \ge 3$ days during rapid growth ($|r| w_P \gtrsim 0.5$), uniform primary events overstate the delay mean (`+21%` on `F1e`; see [Park et al. 2024](https://doi.org/10.1101/2024.01.12.24301247)).
  Use exponentially tilted primary weights in that regime.
- Standard double interval censoring assumes one contiguous primary window $[P_L, P_U]$.
  Document disjoint exposure windows explicitly as a mixture over intervals or a limitation (Charniga Table 3).

## 5. Observed-Scale Visual PPCs and LOO Fallbacks

- Never overlay a continuous latent PDF onto raw doubly interval-censored integer delays.
  Always pass posterior draws through the full observation simulator (primary window, delay, truncation or right censoring, secondary binning) before plotting against empirical bars or ECDFs.
- When pointwise log-likelihoods are unavailable or unreliable in a joint model, state this honestly and evaluate model fit via observed-scale PPCs and held-out prediction rather than reporting invalid LOO/WAIC.

## 6. Unmodelled Field Biases to Document

Report in Stage 5 whenever relevant: susceptible depletion, coprimary or tertiary transmission pairs, reference-cohort conditioning, missing-not-at-random reporting, composed multi-stage delays, and competing risks such as death before hospital discharge.
