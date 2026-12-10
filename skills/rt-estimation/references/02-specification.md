---
stage: 2
requires:
  - rt-analysis-log.md#stage-1
produces:
  - rt-analysis-log.md#stage-2
next: references/03-verify-canonical.md
references:
  - references/gostic-best-practices.md
---

# Stage 02: Model Specification and Scaling Audit

## Entry Gate

Verify that `rt-analysis-log.md` contains a completed `## Stage 1` section.
Do not proceed without a recorded estimand, incidence stream type, and audited delay inputs.
If the user chooses EpiAware Julia packages to implement this model, load the `epiaware-packages` skill (or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Steps

1. **Specify the latent transmission process**.
   Use the discrete renewal equation $I_t = R_t \sum_{l=1}^{L} g_l I_{t-l}$ with lag-1-first generation interval `g[1..L]` (`g_0 = 0`, $\sum_l g_l = 1$).
   Constrain $R_t > 0$ using a log-scale temporal smoothness prior or regulariser (random walk, AR(1), Gaussian process, or penalised splines).
   Declare the pre-$t=1$ seeding history $I_{-h+1:0}$ explicitly (exponential equilibrium history at the Euler–Lotka growth rate for $R_1$, or an estimated seeding path).
   Never leave pre-window infections at zero.
   If using a two-step deconvolution plus sliding-window renewal estimator, declare the window width $\tau$ and midpoint indexing convention explicitly.
2. **Specify the observation process**.
   Map latent infections to expected observations via lag-0-first forward convolution $\mu_t = \alpha_t \sum_{l=0}^{L_w-1} w_l I_{t-l}$ (or regularised statistical deconvolution with propagated uncertainty).
   Never fit $R_t$ directly to report dates, shift counts backward by the mean delay, or apply naive backward delay subtraction without right-edge completeness correction.
   For right-truncated reference-date series, multiply expected counts by $F_{\text{rep}}(T - t)$ inside the likelihood or consume posterior nowcast draws from `nowcasting` Stage 05.
   Never divide $y_t$ by $F_{\text{rep}}(T - t)$ and treat the result as complete data.
   Use a Negative Binomial observation model ($\text{Var}(C_t) = \mu_t + \mu_t^2 / \phi$) for overdispersed counts unless Poisson dispersion is empirically verified.
   Add cyclical day-of-week multipliers ($\sum_{k=1}^7 \omega_k = 7$) or weekly aggregation when Stage 01 detects reporting periodicity.
   Choices across delay convolution, right-truncation handling, and smoothing priors explain most divergence between $R_t$ pipelines ([Abbott et al. 2020](https://doi.org/10.12688/wellcomeopenres.16006.2), [Brockhaus et al. 2023](https://doi.org/10.1371/journal.pcbi.1011653), [Lison et al. 2024](https://doi.org/10.1371/journal.pcbi.1012021)).
3. **Declare one generic prior family**.
   Set weakly informative priors on the baseline $\log R$ level, smoothness scale $\sigma_R$, initial infection level $\log I_0$, and dispersion $\phi$ before inspecting any fixtures.
4. **Run the algorithmic and statistical scaling check**.
   Do not run wall-clock speed benchmarks.
   Verify instead that:
   - Truncated renewal and convolution operators scale $O(S T (L + L_w))$ rather than $O(T^2)$.
   - Smoothness priors avoid $O(T^3)$ exact GP bottlenecks at large $T$ (prefer $O(T)$ state-space priors or $O(T M)$ basis GPs).
   - Use non-centred latent innovations ($\log R_t = \log R_{t-1} + \sigma_R z_t$) in MCMC and marginalise $\log R_{1:T}$ (Laplace or REML) when optimising.
     Never run joint MAP over both $\log R_{1:T}$ and $\sigma_R$, because the hierarchical funnel collapses $\sigma_R \to 0$.
   - Multi-stratum models ($S > 1$) use partial pooling across strata when some strata have sparse counts.
5. **Lock the Stage 03 fixture list**.
   Read `assets/fixtures/README.md` and `assets/fixtures/data/manifest.json` only (never `assets/fixtures/reference/tier2/`).
   Declare applicable fixtures deterministically from Stage 01: `R1` (always mandatory), `R3` (mandatory for count-data models), `R2` (mandatory for real-time or right-truncated reference-date analyses), and `R4` (triggered when daily data show day-of-week periodicity).
   Declare the estimation track before inspecting any reference file (`generative_full_horizon` vs `two_step_deconvolution` for `R1`, and `daily_parametric_dow` vs `weekly_or_7day_aggregated` for `R4`).
   The `weekly_or_7day_aggregated` track is valid only when counts are aggregated or pre-smoothed over 7 days before fitting.
   Log a regime justification for any skipped optional fixture.

## Exit Gate

Append `## Stage 2` to `rt-analysis-log.md` with the equations, generic priors, scaling audit, target implementation file path, and locked Stage 03 fixture list.
Proceed to `references/03-verify-canonical.md`.
