# Stage 4: Fit, Diagnostics, and Criticism

Prerequisite: passing `## Stage 3` in `nowcast-analysis-log.md` with commit SHA and fresh-seed self-simulation.

## Steps

1. **Run prior-predictive checks before fitting real data**.
   For Bayesian models, simulate reporting triangles from the prior and verify that implied counts, completeness curves, and delay tails sit on plausible epidemiological scales.
   Flag any flat or overly narrow prior that produces extreme count blow-up or blocks data learning.
2. **Fit the model and verify numerical convergence**.
   For MCMC, require `split-Rhat <= 1.01`, bulk and tail `ESS >= 400`, zero divergent transitions, and no tree-depth saturation.
   For optimisers or empirical dispersion MLEs, verify convergence from an off-centre starting point and check boundary saturation such as dispersion $\phi \to \infty$ collapsing to Poisson.
   Rerun the Stage 3 prior-sensitivity check at the real sample size and stratification `S`, because sparse recent cells are more prior-sensitive than canonical fixtures.
3. **Inspect posterior-predictive triangle and curve checks**.
   Compare simulated triangle cells against observed cells across delay by lag `d`, totals by report day of week, and recent reference dates.
   Plot completed-count predictive intervals alongside observed-to-date counts $N_t^{\text{obs}}$ and confirm monotonicity ($q_{0.05} \ge N_t^{\text{obs}}$) across every reference date and stratum.
   Stop and revise the model if triangle PPCs show systematic weekend, holiday, or recent-delay residuals.
4. **Audit real-data scaling and structural assumptions**.
   Check whether real $(T, D, S)$ dimensions expose sparse-stratum collapse, excess mass beyond `D`, unmodelled holiday closures, or sudden delay shifts outside `N1`–`N3`.
5. **Hand off retrospective evaluation to `forecast-evaluation`**.
   Evaluate retrospective rolling-origin nowcasts against matured counts using the standalone `forecast-evaluation` skill rather than ad-hoc scripts.
   Let the user choose a baseline in their stack, suggesting the closed-form conjugate Gamma–Poisson or Negative-Binomial formulation as the default mathematical baseline.
   Include dual-scale (`natural` and `log1p`) visual criticism, joint trajectory scores (`es` and `vs` alongside marginal `crps` or `wis`), collective relative scores (average first, then normalise per Pohle et al. 2026), and non-randomised PIT calibration.
   Stop if convergence fails or if the model loses to the declared baseline without a documented reason.

Log `## Stage 4` in `nowcast-analysis-log.md` with convergence metrics, real-data prior sensitivity, triangle PPC findings, scaling audit, and `forecast-evaluation` summary link, then open [05-report-and-handoff.md](05-report-and-handoff.md).
