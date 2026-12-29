# Stage 3: Canonical Verification and Self-Simulation

Prerequisite: `## Stage 2` in `delay-analysis-log.md` with locked fixtures, generic priors, and module path. Read [../assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/delay-distribution/assets/fixtures/README.md) and run `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` before running tests. Never open `assets/fixtures/reference/tier2/` before committing Step 4.

## Steps
1. **Enforce module identity and path-based loading**.
    - Import the exact delay module used by the real or joint model and record its path and `git rev-parse HEAD` SHA in `delay-analysis-log.md`.

    - Load CSV inputs, off-truth evaluation points, and reference JSONs by path with zero hardcoded numeric literals or per-fixture branches.

2. **Run Tier 1 exact likelihood checks**.
    - Read `assets/fixtures/reference/tier1/<id>.json` for each locked fixture. These files hold three off-truth points (`theta_a`, `theta_b`, `theta_c`) and zero ground truth.

    - Confirm binding log-likelihood ratios $\Delta\ell_{ab}$ and $\Delta\ell_{ac}$ match within `rtol <= 1e-4` or `atol <= 1e-3`. Confirm absolute log-likelihoods match within `atol <= 1e-4` when normalised, and canonical PMF, CDF, or survival values at `theta_a` match within `atol <= 1e-6` (`1e-4` for coarse quadrature). Optionally, when your likelihood exposes gradients, confirm `grad_loglik` at `theta_a`, `theta_b`, and `theta_c` (ordered by `grad_param_names`) matches within `rtol <= 1e-4`.

    - Latent-variable MCMC and explicitly declared discretised approximations skip Tier 1 and record why.

3. **Run blind Tier 2 fits and data-dominance check**.
    - Fit the single unmodified delay module to every locked `assets/fixtures/data/<id>.csv` using only observable metadata in `assets/fixtures/data/manifest.json`. Clip `min(s_upper, obs_cutoff)` on `C4` and start from an off-centre initial point.

    - For Bayesian models, verify data dominance on `C1` by refitting under a second generic prior shifted by `+0.5` on the log scale. Confirm the posterior median shifts by `< 0.25` posterior SD and `posterior_sd / prior_sd < 0.2`.

4. **Commit before reveal**.
    - Record all fitted `mean`, `sd`, `q50`, `q95`, 95% intervals, diagnostics, and prior specs in `delay-analysis-log.md`.

    - Create a real `git commit` of the test script and log before reading `assets/fixtures/reference/tier2/`.

5. **Reveal and grade against `assets/fixtures/reference/tier2/<id>.json`**.
    - Grade `mean`, `sd`, `q50`, and `q95` against `reference_mle_by_family[user_family]` for the user's chosen family. Exact frequentist MLE must match within `rtol <= 1e-3`. Bayesian posterior medians and declared approximations must lie within `<= 1.0 * SE` (on `C3`, drop-censored plus right-truncated compares against its `valid_but_inefficient` reference MLE).

    - For 95% intervals, `mean` and `sd` endpoints must lie within `0.25 * ref_ci95_width` of the reference MLE interval, and total width across all four summaries must be `<= 3.0 * ref_ci95_width`.

    - Confirm estimates sit inside `secondary_truth_bands_rel`.

    - On failure, inspect `negative_controls` to isolate the bug, fix the model, and rerun Steps 2 to 5. Never edit fixtures, widen thresholds, or drop a locked fixture.

6. **Run held-out self-simulation recovery**.
    - Simulate a fresh dataset from your exact target model (including covariates, subgroups, or joint structure) with a new seed and verify recovery.

Log `## Stage 3` in `delay-analysis-log.md` with checksum output, module path, git SHA, blind-commit hash, Tier 1 and Tier 2 tables, data-dominance metrics, and self-simulation summary, then open [04-fit-and-diagnose.md](04-fit-and-diagnose.md).
