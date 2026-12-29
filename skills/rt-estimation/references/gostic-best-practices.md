# Best Practices and Common Failure Modes for $R_t$ Estimation

This note distils Gostic et al. (2020, *PLOS Comput Biol* 16(12):e1008409, [doi:10.1371/journal.pcbi.1008409](https://doi.org/10.1371/journal.pcbi.1008409), CC-BY) and the departure taxonomy in `epiforecasts/llm-epi-composition`.

## 1. Choosing the Right Estimand

- **Instantaneous reproduction number ($R_t$, [Cori et al. 2013](https://doi.org/10.1093/aje/kwt133))**: ratio of new infections on day $t$ to total infectiousness $\lambda_t = \sum_{l=1}^{L} g_l I_{t-l}$.
  It depends only on past infections and responds immediately to changes in transmission, making it the standard choice for real-time surveillance.
- **Case reproduction number ($R_c$, [Wallinga & Teunis 2004](https://doi.org/10.1093/aje/kwh255))**: expected secondary infections caused by individuals infected on day $t$.
  It depends on future incidence after day $t$, so it is biased by right censoring in real time and leads step changes retrospectively.
- **Exponential growth rate ($r_t$)**: instantaneous logarithmic rate of change of incidence, linked to $R_t$ via the Euler–Lotka equation $R_t^{-1} = \sum_{l=1}^{L} g_l e^{-r_t l}$.
  Never equate $R_t$ with $r_t$ or with naive count ratios $C_t / C_{t-1}$.
- **Bettencourt–Ribeiro SIR approximation**: implicitly assumes an exponentially distributed generation interval and biases $R_t$ when $R_t \neq 1$.
  Avoid it when the empirical generation interval is non-exponential.

## 2. Delays Back to Infection Are Central

Observed counts (symptom onsets, lab reports, hospitalisations, or deaths) reflect infections that occurred days or weeks earlier.

- **Fitting directly to report dates**: shifts inferred $R_t$ transitions late by approximately the mean infection-to-report delay $\bar{w}$.
- **Naive mean-date shifting**: shifting counts backward by $\text{round}(\bar{w})$ days fails to invert the delay variance, blurs sharp $R_t$ transitions, drops the final $\bar{w}$ days without fixing right truncation, and understates uncertainty.
- **Naive backward delay subtraction**: subtracting delays from observed counts without dividing by the completeness probability $F_w(T - t)$ drives recent inferred infections toward zero.
  This creates an artificial $R_t \to 0$ crash at the end of the series.
- **Recommended approaches**: forward-convolve latent infections inside a generative renewal model ($\mu_t = \alpha_t \sum_{l=0}^{L_w-1} w_l I_{t-l}$), or apply regularised statistical deconvolution (e.g. Richardson–Lucy with right-edge completeness correction) and propagate deconvolution uncertainty into renewal estimation.

## 3. Generation Interval vs Serial Interval and Indexing

- **Lag-1-first generation interval**: this skill and its fixtures choose `g_0 = 0`, so nobody infects anyone on the day they were infected, and `g[1..L]` sums to `1`.
  This is a modelling choice and not a rule: with a short generation interval the day-0 share can matter.
  These skills do not support `g_0 > 0`, so if that share matters, record it as a limitation in `rt-analysis-log.md`.
  Putting day-0 mass into a lag-1 renewal vector shifts the mean generation interval by one day and biases plateau $R_t$ by roughly $e^{\pm r}$ (about $\pm 6\%$ when $R_t = 1.40$ and mean GI is 6 days).
- **Lag-0-first observation delay**: infection-to-observation delays allow same-day events (`w_0 >= 0`), so observation kernels start at lag `0` (`w[0..L_w-1]`, summing to `1`).
- **Serial interval as proxy**: empirical serial intervals often have higher variance than true generation intervals (and can be negative under presymptomatic transmission), which attenuates $R_t$ toward `1` at fixed mean.
  Document when a serial interval is used as a proxy and run sensitivity checks.

## 4. Two Distinct Right-Edge Mechanisms at Cutoff $T$

1. **Report-date series (complete up to $T$)**: infections during $(T - D_{\text{obs}}, T]$ have only partially produced reports by day $T$.
   A generative forward-convolution model naturally loses likelihood information as $t \to T$ and widens credible intervals toward the smoothness prior.
2. **Reference-date series (e.g. symptom onsets observed at cutoff $T$)**: recent counts are right-truncated because late reports have not arrived yet, so $\mathbb{E}[C_t^{\text{obs}}] = F_{\text{rep}}(T - t)\,\mu_t$.
   Fitting without $F_{\text{rep}}(T - t)$ (or upstream nowcast draws) causes a severe artificial $R_t$ crash at the right edge.
   Never plug in $y_t / F_{\text{rep}}(T - t)$ as if it were complete observed data.
   Doing so understates right-edge variance by roughly $1 / F_{\text{rep}}(T - t)$ and collapses interval coverage.

## 5. Observation Noise, Smoothing, and Artefacts

- **Overdispersion**: real surveillance counts almost always exhibit extra-Poisson variance.
  Fitting a Poisson likelihood understates $R_t$ uncertainty and lets daily noise drive spurious $R_t$ oscillations.
  Use a Negative Binomial likelihood ($\text{Var}(C_t) = \mu_t + \mu_t^2 / \phi$) and verify the parameterisation carefully across languages.
- **Strictly positive, smooth $R_t$**: model $\log R_t$ so $R_t > 0$ always holds, and impose temporal smoothness (random walk, AR(1), GP, or splines) rather than unregularised daily $R_t$.
- **Sliding-window width $\tau$**: trailing-window estimators face a bias-variance trade-off where wider $\tau$ reduces variance while blurring transitions and lags true changes by $(\tau - 1) / 2$ days unless re-indexed to the window midpoint.
- **Hierarchical funnel**: never run joint MAP optimisation over both $\log R_{1:T}$ and its innovation scale $\sigma_R$.
  Use non-centred MCMC or marginalise $\log R_{1:T}$ via Laplace or REML.
- **Day-of-week and ascertainment**: weekend reporting dips create 7-day residual periodicity and inflate estimated dispersion if ignored.
  Model cyclical multipliers ($\sum_{k=1}^7 \omega_k = 7$) or aggregate weekly.
  Constant underreporting does not bias $R_t$ in an unconstrained renewal model, whereas time-varying ascertainment $\alpha_t$ directly biases $R_t$.
- **Pipeline divergence**: differences in delay convolution, right-truncation handling, and smoothing priors explain most divergence across $R_t$ pipelines ([Abbott et al. 2020](https://doi.org/10.12688/wellcomeopenres.16006.2), [Brockhaus et al. 2023](https://doi.org/10.1371/journal.pcbi.1011653), [Lison et al. 2024](https://doi.org/10.1371/journal.pcbi.1012021)).
