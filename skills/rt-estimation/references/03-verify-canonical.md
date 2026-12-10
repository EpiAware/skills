---
stage: 3
requires:
  - rt-analysis-log.md#stage-2
produces:
  - rt-analysis-log.md#stage-3
next: references/04-fit-and-diagnose.md
---

# Stage 03: Canonical Fixture Verification

## Entry Gate

Verify that `rt-analysis-log.md` contains a completed `## Stage 2` section with locked fixture triggers and generic priors.
Do not read `assets/fixtures/reference/tier2/` until Step 5 below.

## Steps

1. **Verify fixture integrity and module identity**.
   Run `shasum -a 256 -c SHA256SUMS` from `skills/rt-estimation/assets/fixtures/` and verify every file passes.
   Record the exact file path and git SHA of the user's production $R_t$ module.
   The test script must import and execute that same module rather than a copy.
   Read all fixture CSVs, PMFs, and test trajectories from disk paths with zero inline numeric literals.
2. **Run Tier 1 off-truth operator verification (`assets/fixtures/reference/tier1/`)**.
   For likelihood-exposing generative models, evaluate the deterministic mean recursion (`Recurrence` + `Convolution` + optional completeness or day-of-week multiplier) on the explicit `seed_history` and three off-truth trajectories `a`, `b`, `c` in `assets/fixtures/reference/tier1/<id>.json`.
   Verify expected counts (`rtol <= 1e-6`) and off-truth log-likelihood differences $\Delta\ell_{ab}, \Delta\ell_{ac}$ (`rtol <= 1e-4`, NB2 convention $\text{Var}(Y) = \mu + \mu^2/\phi$).
   Optionally, if your model or custom likelihood exposes gradients, confirm `grad_loglik` at `sample_days` and `phi` (ordered by `grad_param_names`) matches within `rtol <= 1e-4` on trajectories `a`, `b`, and `c`.
   Stochastic latent-infection models and non-generative two-step methods declare their class in `rt-analysis-log.md`, verify their renewal denominator and convolution operator directly, and proceed to Step 3.
3. **Fit applicable fixtures blind and commit before reveal**.
   Run the unmodified production module with one shared generic prior family across every fixture locked in Stage 02 (`assets/fixtures/data/*.csv` and `manifest.json`).
   For two-step sliding-window estimators (e.g. Cori/EpiEstim with window $\tau$), re-index estimates to the window midpoint before recording.
   Create a real `git commit` containing the standalone verification script, generic prior declaration, declared estimation track from Stage 02, production module path and git SHA, and all blind estimates (posterior medians, 95% intervals, and dispersion or day-of-week estimates where applicable).
4. **Run the prior data-dominance check**.
   Refit `R1` (or `R3`) after shifting the prior location of the baseline $\log R$ level (RW initial state, GP mean, AR(1) mean, or spline intercept) by $+0.35$.
   Confirm the mean interior shift is under `0.25` posterior SD and the interior posterior SD is under `0.35` of the interior prior-predictive SD of $\log R_t$.
5. **Reveal `assets/fixtures/reference/tier2/` and score**.
   Compare the committed blind outputs against the locked criteria in `assets/fixtures/reference/tier2/<id>.json`, including the `<= 3x` reference HMC interval width cap.
   Verify that complex models beat (`bar(S)_user / bar(S)_baseline < 1.0`, Pohle et al. 2026 `https://arxiv.org/abs/2612.07524`) the pre-computed closed-form baselines on `R1`, `R2`, and `R3`.
   The baselines cover conjugate Gamma–Poisson (Cori et al. 2013, `https://doi.org/10.1093/aje/kwt133`) and overdispersed BetaPrime or quasi-Poisson (Němcová et al. 2026, `https://doi.org/10.1017/S0950268826101605`).
   Never edit fixtures, widen thresholds, or drop a Stage 02 fixture.
   If any check fails, inspect the negative-control signatures in `assets/fixtures/reference/tier2/<id>.json` to diagnose the bug, fix the production module, and repeat Steps 2 to 5.
6. **Run fresh-seed self-simulation recovery**.
   Simulate one synthetic delayed epidemic from the user's own model in the user's own language with a fresh seed (using a non-trivial time-varying $R_t$) and confirm the model recovers $R_t$ and $\phi$.

## Exit Gate

Append `## Stage 3` to `rt-analysis-log.md` with SHA-256 verification status, production module path and git SHA, commit hash of the blind log, Tier 1 and Tier 2 results, prior data-dominance metrics, and fresh-seed recovery summary.
Proceed to `references/04-fit-and-diagnose.md`.
