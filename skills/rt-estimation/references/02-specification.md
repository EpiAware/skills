# Stage 2: Model Specification and Scaling Audit

Prerequisite: `## Stage 1` in `rt-analysis-log.md` with estimand, incidence stream type, and audited delay inputs.
If the user opts into EpiAware Julia tools, load `epiaware-packages` (`reproduction-number.md`, `composable-recurrences.md` for reporting delays, and `examples-counts.md`) or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages).

## Steps

1. **Specify the latent transmission process**.
   Use the discrete renewal equation $I_t = R_t \sum_{l=1}^{L} g_l I_{t-l}$ with lag-1-first generation interval `g[1..L]` (`g_0 = 0`, $\sum_l g_l = 1$).
   Constrain $R_t > 0$ using a log-scale temporal smoothness prior or regulariser (random walk, AR(1), Gaussian process, or penalised splines).
   Declare the pre-$t=1$ seeding history $I_{-h+1:0}$ explicitly using an exponential equilibrium history at the Euler–Lotka growth rate for $R_1$ or an estimated seeding path.
   Never leave pre-window infections at zero.
   For a two-step deconvolution plus sliding-window renewal estimator, declare window width $\tau$ and midpoint indexing explicitly.
2. **Specify the observation process**.
   Map latent infections to expected observations via lag-0-first forward convolution $\mu_t = \alpha_t \sum_{l=0}^{L_w-1} w_l I_{t-l}$ or regularised statistical deconvolution with propagated uncertainty.
   Never fit $R_t$ directly to report dates, shift counts backward by the mean delay, or apply naive backward delay subtraction without right-edge completeness correction.
   For right-truncated reference-date series, multiply expected counts by $F_{\text{rep}}(T - t)$ inside the likelihood or consume posterior nowcast draws from `nowcasting` Stage 5.
   Never divide $y_t$ by $F_{\text{rep}}(T - t)$ and treat the result as complete data.
   Use a Negative Binomial observation model ($\text{Var}(C_t) = \mu_t + \mu_t^2 / \phi$) unless Poisson dispersion is empirically verified.
   Add cyclical day-of-week multipliers ($\sum_{k=1}^7 \omega_k = 7$) or weekly aggregation when Stage 1 detects reporting periodicity.
   See [gostic-best-practices.md](gostic-best-practices.md) for why delay, truncation, and smoothing choices drive divergence between $R_t$ pipelines.
3. **Declare one generic prior family**.
   Set weakly informative priors on baseline $\log R$, smoothness scale $\sigma_R$, initial infection level $\log I_0$, and dispersion $\phi$ before inspecting any fixtures.
4. **Run the algorithmic and statistical scaling check**.
   Do not run wall-clock speed benchmarks.
   Verify that truncated renewal and convolution operators scale $O(S T (L + L_w))$ rather than $O(T^2)$, and that smoothness priors avoid $O(T^3)$ exact GP bottlenecks at large $T$.
   Use non-centred latent innovations ($\log R_t = \log R_{t-1} + \sigma_R z_t$) in MCMC and marginalise $\log R_{1:T}$ via Laplace or REML when optimising.
   Never run joint MAP over both $\log R_{1:T}$ and $\sigma_R$, because the hierarchical funnel collapses $\sigma_R \to 0$.
   Use partial pooling across strata when $S > 1$ includes sparse counts.
5. **Lock the Stage 3 fixture list**.
   Read [../assets/fixtures/README.md](../assets/fixtures/README.md) and `assets/fixtures/data/manifest.json` only, never `assets/fixtures/reference/tier2/`.
   Lock fixtures deterministically from Stage 1: `R1` (always mandatory), `R3` (mandatory for count-data models), `R2` (mandatory for right-truncated reference-date series), and `R4` (when daily data show day-of-week periodicity).
   Declare the estimation track before inspecting references (`generative_full_horizon` vs `two_step_deconvolution` on `R1`, and `daily_parametric_dow` vs `weekly_or_7day_aggregated` on `R4`).
   The `weekly_or_7day_aggregated` track is valid only when counts are aggregated or pre-smoothed over 7 days before fitting.
   Record a regime justification for every skipped optional fixture.

Log `## Stage 2` in `rt-analysis-log.md` with equations, generic priors, scaling audit, target module path, and locked Stage 3 fixtures, then open [03-verify-canonical.md](03-verify-canonical.md).
