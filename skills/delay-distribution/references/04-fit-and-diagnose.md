---
stage: 04-fit-and-diagnose
requires: delay-analysis-log.md#stage-03
produces: delay-analysis-log.md#stage-04
next: references/05-report-and-handoff.md
---

# Stage 04: Fit, Diagnose, and Criticise on Real Data

Fit the verified delay module to the real linelist, inspect convergence and observed-scale predictive fit, and compare candidate families.
Consult [modelling-pitfalls.md](modelling-pitfalls.md) when diagnosing tail instability or prior sensitivity.

## Entry Gate

- Verify `delay-analysis-log.md` contains a passing `## Stage 03` record and that the exact verified module (same path and SHA) is imported here.

## Steps

1. **Prior-predictive calibration (Bayesian models)**.
   - Simulate delays from the prior before conditioning on real data and confirm matched plausible intervals across candidate families (e.g. Gamma, LogNormal, Weibull) without implausible mass at 0 or extreme tails.
2. **Fit candidate families and truncation sensitivity**.
   - Fit every candidate family declared in Stage 02 using the verified delay module.
   - Where right truncation applies, fit both the truncation-adjusted model and an unadjusted doubly interval-censored comparator so both can be reported per Charniga Table 2.
   - Fit planned subgroup or hierarchical models jointly where sample size supports them.
     For multiple-infector serial intervals, run a sensitivity fit restricting to high-confidence pairs (Charniga Table 3).
3. **Audit convergence and scaling diagnostics**.
   - **Bayesian MCMC**: check $\hat{R} < 1.05$ (target `< 1.01`), bulk and tail ESS (`>= 400`), divergent transitions (`0`, or investigate and reparameterise via non-centred / log-mean-log-shape transforms), E-BFMI, and visual trace plots.
   - **Frequentist MLE**: check optimiser convergence flags, positive-definite Hessian at the optimum, and agreement from multiple dispersed starting points.
   - Passing Stage 03 at $N=600\text{--}800$ does not guarantee prior insensitivity at real sample size (for example, $N \approx 30$).
     Rerun a shifted-prior sensitivity check at the real $N$ and inspect sparse-stratum shrinkage and overparameterised tails (such as Student-$t$ ESS collapse).
4. **Perform observed-scale visual posterior predictive checks (PPCs)**.
   - Simulate new observations through the full observation model (latent primary time, continuous delay, right truncation or right censoring, secondary interval binning) and overlay predictive intervals on the empirical histogram and ECDF of observed delays.
   - Never plot raw continuous latent densities directly against doubly interval-censored integer observations without passing through the observation operator.
5. **Compare candidate families**.
   - Compare models using LOO-CV / WAIC (Bayesian) or AIC / BIC (frequentist) alongside the visual PPCs.
   - Where pointwise log-likelihoods are unavailable or obstructed in a complex joint model, state this openly and rely on observed-scale visual PPCs and held-out predictive checks rather than forcing invalid information criteria.
   - If the user agrees to an optional implementation cross-check on real data, compare results against an EpiAware Julia implementation via the `epiaware-packages` skill (or [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Stop Rules

- Do not advance to Stage 05 while MCMC chains fail convergence, Hessian matrices are non-positive-definite, or visual PPCs reveal gross mismatch (e.g. unmodelled multimodality, misordered truncation, or unmodelled negative delays).

## Exit Gate

Append `## Stage 04` to `delay-analysis-log.md` with prior-predictive summary, convergence diagnostics across all families, real-$N$ prior-sensitivity result, PPC findings, and model comparison table.
Then proceed to [05-report-and-handoff.md](05-report-and-handoff.md).
