# Stage 3: Canonical Fixture Verification

Prerequisite: `## Stage 2` in `rt-analysis-log.md` with locked fixture triggers and generic priors.
Run `shasum -a 256 -c SHA256SUMS` from `skills/rt-estimation/assets/fixtures/` before testing, and never open `assets/fixtures/reference/tier2/` before Step 5.

## Steps

1. **Verify module identity and path-based loading**.
   Record the exact file path and git SHA of the user's production $R_t$ module, and import that same module rather than a copy.
   Read all fixture CSVs, PMFs, and test trajectories from disk paths with zero inline numeric literals.
2. **Run Tier 1 off-truth operator verification (`assets/fixtures/reference/tier1/`)**.
   For likelihood-exposing generative models, evaluate the deterministic mean recursion (`Recurrence` plus `Convolution` plus optional completeness or day-of-week multiplier) on `seed_history` and the three off-truth trajectories `a`, `b`, and `c` in `assets/fixtures/reference/tier1/<id>.json`.
   Verify expected counts (`rtol <= 1e-6`) and off-truth log-likelihood differences $\Delta\ell_{ab}$ and $\Delta\ell_{ac}$ (`rtol <= 1e-4`, NB2 convention $\text{Var}(Y) = \mu + \mu^2/\phi$).
   Optionally, when your likelihood exposes gradients, confirm `grad_loglik` at `sample_days` and `phi` (ordered by `grad_param_names`) matches within `rtol <= 1e-4` on trajectories `a`, `b`, and `c`.
   Stochastic latent-infection models and non-generative two-step methods declare their class in `rt-analysis-log.md`, verify their renewal denominator and convolution operator directly, and proceed to Step 3.
3. **Fit applicable fixtures blind and commit before reveal**.
   Run the unmodified production module with one shared generic prior family across every fixture locked in Stage 2 (`assets/fixtures/data/*.csv` and `manifest.json`).
   For two-step sliding-window estimators such as Cori or EpiEstim with window $\tau$, re-index estimates to the window midpoint before recording.
   Create a real `git commit` containing the standalone verification script, generic prior declaration, Stage 2 estimation track, production module path and git SHA, and all blind estimates (posterior medians, 95% intervals, and dispersion or day-of-week estimates).
4. **Run the prior data-dominance check**.
   Refit `R1` or `R3` after shifting the prior location of the baseline $\log R$ level by $+0.35$.
   Confirm the mean interior shift is under `0.25` posterior SD and the interior posterior SD is under `0.35` of the interior prior-predictive SD of $\log R_t$.
5. **Reveal `assets/fixtures/reference/tier2/` and score**.
   Compare committed blind outputs against `assets/fixtures/reference/tier2/<id>.json`, including the `<= 3x` reference HMC interval width cap.
   Verify that complex models beat ($\bar{S}_{\text{user}} / \bar{S}_{\text{baseline}} < 1.0$, [Pohle et al. 2026](https://arxiv.org/abs/2612.07524)) the pre-computed closed-form baselines on `R1`, `R2`, and `R3`.
   Those baselines cover conjugate Gamma–Poisson ([Cori et al. 2013](https://doi.org/10.1093/aje/kwt133)) and overdispersed BetaPrime or quasi-Poisson ([Němcová et al. 2026](https://doi.org/10.1017/S0950268826101605)).
   Never edit fixtures, widen thresholds, or drop a Stage 2 fixture.
   On failure, inspect `negative_controls` to isolate the bug, fix the production module, and repeat Steps 2 to 5.
6. **Run fresh-seed self-simulation recovery**.
   Simulate one synthetic delayed epidemic from the user's own model with a fresh seed and a non-trivial time-varying $R_t$, and confirm recovery of $R_t$ and $\phi$.

Log `## Stage 3` in `rt-analysis-log.md` with checksum status, module path, git SHA, blind-commit hash, Tier 1 and Tier 2 results, data-dominance metrics, and self-simulation summary, then open [04-fit-and-diagnose.md](04-fit-and-diagnose.md).
