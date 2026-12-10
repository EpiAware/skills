---
stage: 4
requires:
  - rt-analysis-log.md#stage-3
produces:
  - rt-analysis-log.md#stage-4
next: references/05-report-and-handoff.md
references:
  - references/gostic-best-practices.md
---

# Stage 04: Fit, Diagnostics, and Criticism

## Entry Gate

Verify that `rt-analysis-log.md` contains a passing `## Stage 3` verification record.
Do not fit the real dataset until canonical fixture verification and fresh-seed self-simulation pass.

## Steps

1. **Run prior-predictive checks**.
   Draw trajectories from the declared priors before conditioning on observed data.
   Confirm $R_t$ stays strictly positive, initial infection trajectories stay within plausible orders of magnitude, and prior-predictive counts bracket the observed series without numerical overflow.
2. **Fit the verified production module to the real data**.
   Use the exact module verified in Stage 03 (same file path and core operators).
   If modelling multiple strata ($S > 1$), check that sparse strata pool cleanly without unidentifiable local trajectories.
3. **Check convergence and numerical stability**.
   - *MCMC*: verify `Rhat < 1.05`, bulk and tail ESS are sufficient (target `>= 400`), zero divergent transitions, and no treedepth saturation.
   - *Optimisation or Laplace*: verify gradient norm convergence, positive-definite Hessian, and agreement across at least two distinct starting points.
     Confirm no hyperparameter collapsed onto a boundary ($\sigma_R \to 0$ or $\phi \to \infty$).
4. **Inspect observed-scale visual posterior predictive checks (PPCs)**.
   Plot posterior-predictive case counts $C_t^{\text{rep}}$ (50% and 95% intervals) against observed $C_t$ on both natural and $\log(y + 1)$ scales.
   Inspect Pearson residuals over time and check lag-7 residual autocorrelation for unmodelled day-of-week structure.
   Inspect the right edge $(T - D_{\text{obs}}, T]$ to verify that $R_t$ intervals widen honestly as observation information decays.
5. **Run sensitivity analyses at the real sample size**.
   - *GI and delay uncertainty*: refit with posterior draws (or plausible low/high bounds) from `delay-distribution` Stage 05 because Stage 03 fixed-PMF fixtures do not test delay-uncertainty propagation.
   - *Prior sensitivity*: repeat the baseline-level prior shift check at the real data scale, especially when counts are small ($C_t < 20$) or series are short.
   - *Smoothness sensitivity*: compare at least one alternative smoothness strength or prior family to confirm key transitions and $P(R_t > 1)$ conclusions are not artefacts of over-smoothing.
6. **Hand off forecast evaluation if projecting forward**.
   If the model generates multi-horizon case forecasts beyond $T$, invoke the standalone `forecast-evaluation` skill for multi-scale visual criticism, multivariate trajectory scoring (`es`/`vs`), and collective relative scores.
   If the user agrees to an optional implementation cross-check on real data, compare results against an EpiAware Julia implementation via the `epiaware-packages` skill (or [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Stop or Loop Rules

If convergence fails, visual PPCs show systematic misfit, or lag-7 residual autocorrelation persists, return to `references/02-specification.md` and log the revision in `rt-analysis-log.md`.

## Exit Gate

Append `## Stage 4` to `rt-analysis-log.md` with convergence metrics, visual PPC findings, GI/delay and prior sensitivity summaries, and the date range where right-edge estimates are prior-dominated.
Proceed to `references/05-report-and-handoff.md`.
