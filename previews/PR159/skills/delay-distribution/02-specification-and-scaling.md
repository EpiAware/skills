# Stage 2: Model Specification, Scaling, and Fixture Selection

Prerequisite: `## Stage 1` in `delay-analysis-log.md` with estimand, ascertainment direction, closure cutoff, and bias classification. Consult [modelling-pitfalls.md](modelling-pitfalls.md) for parameter conversions, operation ordering, and latent-variable Jacobians. If the user opts into EpiAware Julia tools, load `epiaware-packages` (`censored-distributions.md`, `distributions-inference.md` for fitting, and `examples-delays.md`) or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages).

## Steps
1. **Specify the latent delay process**.
    - Select at least two candidate families per Charniga Table 2: Gamma, LogNormal, or Weibull for positive delays, and Normal or SkewNormal for signed serial intervals.

    - Write down explicit parameterisations (Gamma shape with scale or rate; LogNormal `meanlog` and `sdlog`) and verify conversions to mean, SD, and quantiles.

    - For Bayesian model comparisons, declare one generic weakly informative prior calibrated to a matched prior-predictive delay range across families. Never use flat priors and never tune priors to canonical fixtures.

2. **Specify the observation model**.
    - Lock the operation order `primary -> truncate -> secondary bin` and clip partial final bins to `min(s_upper, obs_cutoff)`.

    - For primary-ascertained right-censored cohorts, pair the untruncated doubly interval-censored likelihood on observed cases with primary-censored survival `ccdf(primary_censored(dist, pe), T - P_L)` on right-censored cases.

    - For latent-variable MCMC on overlapping windows ($S_L < P_U$), include the effective-window Jacobian or marginalise primary-event times directly ([primarycensored](https://doi.org/10.5281/zenodo.13632838), [docs](https://primarycensored.epinowcast.org/)).

    - When the delay sits inside a joint model such as simultaneous $R_t$ and delay estimation, isolate the single delay function imported by both Stage 3 tests and the full model.

3. **Check algorithmic and statistical scaling ($N$, $T$, $D$, $S$)**.
    - Compare $2N$ latent-event augmentation against marginalised or unique-interval-aggregated likelihoods as $N$ grows. Aggregate identical `(p_lower, p_upper, s_lower, s_upper, is_right_censored, obs_cutoff)` tuples when $N$ is large.

    - Confirm quadrature or discrete grids scale linearly with unique truncation bounds $D_i$ and capped support $D_{\max}$, not $O(N T)$.

    - Prefer joint hierarchical partial pooling over independent subgroup fits when strata have small sample sizes.

    - Skip raw wall-clock speed, GPU, and autodiff micro-benchmarks.

4. **Lock the Stage 3 canonical fixture list**.
    - Mandatory baseline: `C1_dic_daily_short`.

    - Regime-triggered fixtures: `C2_dic_mixed_windows` for variable or overlapping windows, `C3_rcens_dic` for primary-ascertained right censoring, `C4_outbreak_trunc_partial` for right truncation or outbreak growth, `F1e_dic_tilted_primary` for wide primary windows under rapid growth, and `F5_serial_interval_signed` for negative serial intervals.

    - Record a regime justification for every omitted fixture.

Log `## Stage 2` in `delay-analysis-log.md` with candidate families, explicit parameterisations, generic priors, scaling choices, module file path, and locked fixtures, then open [03-verify-canonical.md](03-verify-canonical.md).
