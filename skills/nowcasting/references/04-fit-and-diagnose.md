# Stage 4: Fit, Diagnostics, and Criticism

## Entry Gate

Verify that `nowcast-analysis-log.md` records a passing Stage 3 verification (including commit SHA and fresh-seed self-simulation).

## Steps

1. **Run prior-predictive checks before fitting real data**.
   For Bayesian models, simulate reporting triangles from the prior and verify that implied counts, completeness curves, and delay tails sit on plausible epidemiological scales.
   Flag any flat or overly narrow prior that produces extreme count blow-up or blocks data learning.
2. **Fit the model and verify numerical convergence**.
   For MCMC, verify `Rhat < 1.05`, adequate bulk and tail ESS, acceptable divergence rate, and no tree-depth saturation.
   For optimisers or empirical dispersion MLEs, verify convergence from an off-centre starting point and check boundary saturation (for example dispersion $\phi \to \infty$ collapsing to Poisson).
   Rerun the Stage 3 prior-sensitivity check at the real sample size and stratification `S`, where sparse recent cells are more prior-sensitive than on canonical fixtures.
3. **Inspect posterior-predictive triangle and curve checks**.
   Compare simulated triangle cells against observed cells across three slices: delay distribution by lag `d`, totals by report day of week, and recent reference dates.
   Plot completed-count predictive intervals alongside observed-to-date counts $N_t^{\text{obs}}$ and confirm monotonicity ($q_{0.05} \ge N_t^{\text{obs}}$) across every reference date and stratum.
4. **Audit real-data scaling and structural assumptions**.
   Check whether real $(T, D, S)$ dimensions expose sparse-stratum collapse, excess mass beyond `D`, unmodelled holiday closures, or sudden delay regime shifts not covered by `N1`–`N3`.
5. **Hand off retrospective evaluation to `forecast-evaluation`**.
   Do not invent ad-hoc scoring scripts here.
   Evaluate retrospective rolling-origin nowcasts against matured counts using the standalone `forecast-evaluation` skill if installed.
   Let the user choose a baseline in their own stack, suggesting the closed-form conjugate Gamma–Poisson or Negative-Binomial formulation as the default mathematical baseline.
   Include dual-scale (`natural` and `log1p`) visual criticism, joint trajectory scores (`es` and `vs` alongside marginal `crps` or `wis`), collective relative scores (average first, then normalise per Pohle et al. 2026) against that baseline, and non-randomised PIT calibration.
   If the user agrees to an optional implementation cross-check on real data, compare results against an EpiAware Julia implementation via the `epiaware-packages` skill (or [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages) and the [`ComposableRecurrences.jl` nowcasting tutorial](https://composablerecurrences.epiaware.org/dev/tutorials/delays-and-reporting/nowcasting.html)).

## Stop Rules

- Stop and revise the model if triangle PPCs show systematic weekend, holiday, or recent-delay residuals.
- Stop if sampler convergence fails or if the model loses to the declared baseline without a documented reason.

## Exit Gate

Append convergence metrics, real-data prior sensitivity, triangle PPC findings, scaling audit, and `forecast-evaluation` summary link to `nowcast-analysis-log.md`.
Proceed to [05-report-and-handoff.md](05-report-and-handoff.md).
