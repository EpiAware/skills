# Stage 4: Fit, Diagnostics, and Criticism

Prerequisite: passing `## Stage 3` in `rt-analysis-log.md` with verified module path, git SHA, and fresh-seed self-simulation.

## Steps

1. **Run prior-predictive checks**.
   Draw trajectories from the declared priors before conditioning on observed data.
   Confirm $R_t$ stays strictly positive, initial infection trajectories stay within plausible orders of magnitude, and prior-predictive counts bracket the observed series without numerical overflow.
2. **Fit the verified production module to real data**.
   Use the exact module verified in Stage 3 with the same file path and core operators.
   When modelling multiple strata ($S > 1$), check that sparse strata pool cleanly without unidentifiable local trajectories.
3. **Check convergence and numerical stability**.
   - *MCMC*: require `split-Rhat <= 1.01`, bulk and tail `ESS >= 400`, zero divergent transitions, and no treedepth saturation.
   - *Optimisation or Laplace*: verify gradient norm convergence, a positive-definite Hessian, agreement across at least two dispersed starting points, and no hyperparameter boundary collapse ($\sigma_R \to 0$ or $\phi \to \infty$).
4. **Inspect observed-scale visual posterior predictive checks (PPCs)**.
   Plot posterior-predictive case counts $C_t^{\text{rep}}$ against observed $C_t$ on both natural and $\log(y + 1)$ scales using nested 30%, 60%, and 90% credible ribbons (no median line) plus 50 to 100 thinned posterior trajectories.
   Inspect Pearson residuals over time and check lag-7 residual autocorrelation for unmodelled day-of-week structure.
   Inspect the right edge $(T - D_{\text{obs}}, T]$ to verify that $R_t$ intervals widen honestly as observation information decays.
   If convergence fails, visual PPCs show systematic misfit, or lag-7 autocorrelation persists, return to [02-specification.md](02-specification.md) and log the revision.
5. **Run sensitivity analyses at the real sample size**.
   - *GI and delay uncertainty*: refit across posterior draws (or plausible low and high bounds) from `delay-distribution` Stage 5, because Stage 3 fixed-PMF fixtures do not test delay-uncertainty propagation.
   - *Prior sensitivity*: repeat the baseline-level prior shift check at the real data scale, especially when counts are small ($C_t < 20$) or series are short.
   - *Smoothness sensitivity*: compare at least one alternative smoothness strength or prior family to confirm key transitions and $P(R_t > 1)$ conclusions are not artefacts of over-smoothing.
6. **Hand off forecasting and forecast evaluation when projecting forward**.
   Use `epidemic-forecasting` to specify damped multi-horizon projections beyond $T$, and pass multi-origin forecast draws to `forecast-evaluation` for visual criticism, multivariate trajectory scoring (`es` and `vs`), and collective relative scores.

Log `## Stage 4` in `rt-analysis-log.md` with convergence metrics, visual PPC findings, GI/delay and prior sensitivity summaries, and the date range where right-edge estimates are prior-dominated, then open [05-report-and-handoff.md](05-report-and-handoff.md).
