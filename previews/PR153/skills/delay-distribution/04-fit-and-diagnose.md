# Stage 4: Fit, Diagnose, and Criticise on Real Data

Prerequisite: passing `## Stage 3` in `delay-analysis-log.md` using the exact same module path and git SHA. Consult [modelling-pitfalls.md](modelling-pitfalls.md) when diagnosing tail instability, prior sensitivity, or visual PPC mismatch.

## Steps
1. **Calibrate prior-predictive checks (Bayesian models)**.
    - Simulate delays from the prior before conditioning on real data.

    - Confirm matched plausible intervals across candidate families without implausible mass at zero or extreme tails.

2. **Fit candidate families and truncation sensitivity**.
    - Fit every candidate family declared in Stage 2 using the verified delay module.

    - Where right truncation applies, fit both the truncation-adjusted model and an unadjusted doubly interval-censored comparator so both appear side by side per Charniga Table 2.

    - Fit planned subgroup or hierarchical models jointly where sample size supports them.

    - Route multi-infector serial-interval clusters and high-confidence-pair sensitivity fits to `transmission-pairs`.

3. **Audit convergence and real-$N$ prior sensitivity**.
    - For Bayesian MCMC, require `split-Rhat <= 1.01`, bulk and tail `ESS >= 400`, zero divergent transitions, healthy _energy Bayesian fraction of missing information_ (E-BFMI), and clean visual trace plots. Investigate and reparameterise via non-centred or log-mean and log-shape transforms if divergences appear.

    - For frequentist MLE, verify optimiser convergence flags, a positive-definite Hessian at the optimum, and agreement from dispersed starting points.

    - Rerun a shifted-prior sensitivity check at the real sample size $N$, because passing Stage 3 on large fixtures does not rule out prior sensitivity at $N \approx 20\text{--}50$.

4. **Run observed-scale visual posterior predictive checks (PPCs)**.
    - Simulate new observations through the full observation model (primary window, continuous delay, truncation or censoring, and secondary binning) and overlay predictive intervals on the empirical histogram and ECDF.

    - Never plot raw continuous latent densities directly against doubly interval-censored integer observations.

5. **Compare candidate families**.
    - Compare models using LOO-CV or WAIC (Bayesian) or AIC and BIC (frequentist) alongside visual PPCs.

    - Where pointwise log-likelihoods are unavailable in a joint model, state this openly and rely on observed-scale visual PPCs and held-out predictive checks.

    - Do not advance to Stage 5 while convergence fails, Hessians are non-positive-definite, or visual PPCs show gross mismatch.

Log `## Stage 4` in `delay-analysis-log.md` with prior-predictive summary, convergence diagnostics across families, real-$N$ prior-sensitivity results, PPC findings, and model comparisons, then open [05-report-and-handoff.md](05-report-and-handoff.md).
