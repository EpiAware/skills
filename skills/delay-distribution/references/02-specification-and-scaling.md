---
stage: 02-specification-and-scaling
requires: delay-analysis-log.md#stage-01
produces: delay-analysis-log.md#stage-02
next: references/03-verify-canonical.md
---

# Stage 02: Model Specification, Scaling, and Fixture Selection

Separate the latent delay process from the observation model before writing estimation code.
Consult [modelling-pitfalls.md](modelling-pitfalls.md) to avoid parameterisation, ordering, and Jacobian errors.
If the user chooses EpiAware Julia packages to implement this model, load the `epiaware-packages` skill (or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Entry Gate

- Verify `delay-analysis-log.md` contains `## Stage 01` with estimand, ascertainment direction, data-closure cutoff, and bias classification.
- Refuse to proceed if Stage 01 is missing.

## Steps

1. **Specify the latent delay process**.
   - Select at least two candidate families per Charniga Table 2 (Gamma, LogNormal, or Weibull for positive delays, and Normal or SkewNormal for signed serial intervals).
   - Write down the exact parameterisation (Gamma shape and scale versus rate, and LogNormal `meanlog` and `sdlog` versus natural mean and SD).
     Verify all conversions to mean, SD, and quantiles.
   - Where comparing families under Bayesian inference, choose one generic, weakly informative prior family calibrated to a matched prior-predictive delay range across families (never flat priors and never tuned to canonical fixtures).
2. **Specify the observation model**.
   - Lock the operation order: primary censoring first, then truncation (if secondary-ascertained), then secondary interval censoring (`primary -> truncate -> secondary bin`).
   - Clip partial final bins to `min(s_upper, obs_cutoff)`.
   - For primary-ascertained right-censored cohorts, pair the doubly interval-censored likelihood (without truncation division) with primary-censored survival `ccdf(primary_censored(dist, pe), T - P_L)` for right-censored records.
   - For latent-variable MCMC with overlapping windows ($S_L < P_U$), include the per-draw Jacobian for the effective secondary window $S_U - \max(S_L, t_P)$ (or sample unconstrained on $[S_L, S_U]$ subject to $t_P < t_S$).
   - Where the delay sits inside a joint model (such as simultaneous $R_t$ and delay estimation), isolate the exact delay function imported by both Stage 03 tests and the full model.
3. **Check algorithmic and statistical scaling ($N$, $T$/$D$, $S$)**.
   - Compare $2N$ latent-event augmentation against marginalised or unique-interval-aggregated likelihoods as $N$ grows.
     Marginalising primary-event times directly avoids sampling latent timestamps per observation ([primarycensored](https://doi.org/10.5281/zenodo.13632838), [docs](https://primarycensored.epinowcast.org/)).
     Aggregate identical `(p_lower, p_upper, s_lower, s_upper, is_right_censored, obs_cutoff)` tuples when $N$ is large.
   - **Time horizon and max lag ($T$, $D$)**: Confirm quadrature or discrete-bin grids scale linearly with unique truncation bounds $D_i$ and capped support $D_{\max}$, not $O(N T)$.
   - **Strata ($S$)**: When stratifying across groups or locations, prefer joint hierarchical partial pooling over independent subgroup fits when strata have small sample sizes, and check parameter dimensionality against sparse-stratum counts.
   - Do not run wall-clock speed, GPU, or autodiff micro-benchmarks.
4. **Lock the Stage 03 canonical fixture list**.
   - Mandatory for all models: `C1_dic_daily_short`.
   - Triggered by Stage 01 regime: `C2_dic_mixed_windows` (unequal, variable, or overlapping windows), `C3_rcens_dic` (primary-ascertained right censoring), `C4_outbreak_trunc_partial` (right truncation or growing outbreak), `F1e_dic_tilted_primary` (wide primary window under rapid growth), `F5_serial_interval_signed` (negative serial intervals).
   - Log a regime justification for every omitted fixture.

## Exit Gate

Append `## Stage 02` to `delay-analysis-log.md` with candidate families, explicit parameterisations, generic prior specification, scaling choices, delay module file path, and locked Stage 03 fixture list.
Then proceed to [03-verify-canonical.md](03-verify-canonical.md).
