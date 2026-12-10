---
stage: 03-verify-canonical
requires: delay-analysis-log.md#stage-02
produces: delay-analysis-log.md#stage-03
next: references/04-fit-and-diagnose.md
---

# Stage 03: Canonical Verification and Self-Simulation

Verify the isolated delay module on known-good static fixtures and fresh self-simulated data before fitting real linelist data.
Read [../assets/fixtures/README.md](../assets/fixtures/README.md) first.
Do not open `assets/fixtures/reference/tier2/` until Step 5.

## Entry Gate

- Verify `delay-analysis-log.md` contains `## Stage 02` with the locked fixture list, generic prior spec, and delay module path.
- Run `shasum -a 256 -c SHA256SUMS` inside the skill's `assets/fixtures/` directory and confirm every checksum passes.
- Optional runtime permission rule: deny reads to `**/assets/fixtures/reference/tier2/**` until Step 4 is committed.

## Steps

1. **Enforce module identity and path-based loading**.
   - Import the exact delay module used by the real or joint model (never a standalone copy) and record its file path and `git rev-parse HEAD` SHA in `delay-analysis-log.md`.
   - Write your test runner in the user's chosen language to read CSV inputs, off-truth evaluation points, and later reference JSONs by path with zero hardcoded numeric literals or per-fixture branches.
2. **Run Tier 1 exact likelihood checks (likelihood-exposing methods)**.
   - Read `assets/fixtures/reference/tier1/<id>.json` for each locked fixture (three off-truth points `theta_a`, `theta_b`, `theta_c` with zero truth).
   - Confirm binding log-likelihood ratios $\Delta\ell_{ab}$ and $\Delta\ell_{ac}$ match within `rtol <= 1e-4` (or `atol <= 1e-3`).
     Confirm absolute log-likelihoods match within `atol <= 1e-4` when normalised, and canonical PMF, CDF, or survival values at `theta_a` match within `atol <= 1e-6` (`1e-4` for coarse quadrature).
     Optionally, if your delay likelihood exposes gradients, confirm `grad_loglik` at `theta_a`, `theta_b`, and `theta_c` (ordered by `grad_param_names`) matches within `rtol <= 1e-4`.
   - Latent-variable MCMC and explicitly declared discretised approximations skip Tier 1 and record why in `delay-analysis-log.md`.
3. **Run blind Tier 2 fits and data-dominance check**.
   - Fit the single unmodified delay module to every locked `assets/fixtures/data/<id>.csv` using only observable metadata in `assets/fixtures/data/manifest.json` (remembering to clip `min(s_upper, obs_cutoff)` on `C4`).
   - Run from an off-centre starting point to verify optimiser or sampler convergence.
   - For Bayesian models, verify data dominance on `C1` by refitting under a second generic prior shifted in location (for example, +0.5 on log-scale).
     Confirm the posterior median shifts by `< 0.25` posterior SD and `posterior_sd / prior_sd < 0.2`.
4. **Commit before reveal**.
   - Record all fitted `mean`, `sd`, `q50`, `q95`, 95% CIs/CrIs, diagnostics, and prior specs in `delay-analysis-log.md`, and create a real `git commit` of the test script and log before reading `assets/fixtures/reference/tier2/`.
5. **Reveal and grade against `assets/fixtures/reference/tier2/<id>.json`**.
   - Grade all four summaries (`mean`, `sd`, `q50`, `q95`) against `reference_mle_by_family[user_family]` for the user's chosen family (parameter checks are optional when parameterisations match).
     Exact frequentist MLE must match within `rtol <= 1e-3`.
     Bayesian posterior medians and declared discretised approximations must lie within `<= 1.0 * SE` (on `C3`, drop-censored plus right-truncated compares against its dedicated `valid_but_inefficient` reference MLE).
   - Where 95% CIs or CrIs are produced, `mean` and `sd` endpoints must lie within `0.25 * ref_ci95_width` of the reference MLE interval.
     Total interval width for `mean`, `sd`, `q50`, and `q95` must be `<= 3.0 * ref_ci95_width` (width-only for right-skewed `q50` and `q95`).
   - **Secondary check**: Estimates sit inside `secondary_truth_bands_rel`.
   - If a fixture fails, compare against `negative_controls` to diagnose the exact bug, fix the model, and re-run Steps 2–5.
6. **Mandatory held-out self-simulation recovery**.
   - In the user's language, simulate a fresh dataset from your exact target model (including any extra covariates, subgroups, or joint structure) with a new random seed and verify parameter and summary recovery.

## Stop Rules

- Never edit `assets/fixtures/`, widen thresholds, drop a locked fixture, or add fixture-specific hacks.
- Stop and fix the model if any Tier 1 check, Tier 2 primary check, or self-simulation fails.

## Exit Gate

Append `## Stage 03` to `delay-analysis-log.md` with checksum verification output, module path and git SHA, commit hash of the blind run, Tier 1/Tier 2 results table, data-dominance metrics, and self-simulation summary.
Then proceed to [04-fit-and-diagnose.md](04-fit-and-diagnose.md).
