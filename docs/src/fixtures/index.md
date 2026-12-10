# [Fixtures and Known-Good Solutions](@id fixtures-overview)

Every modelling skill ships a compact suite of static CSV and JSON fixtures under `skills/<domain>/assets/fixtures/`.
Skill users run their own estimator in their own language and test runner against these plain files, with zero Julia or Python dependency at user runtime.

## Two-Tier Verification Protocol

Verification separates deterministic operator checks from full statistical estimation so every valid paradigm has a fair check.

1. **Tier 1 (`reference/tier1/`)** checks deterministic PMFs, CDFs, survival probabilities, renewal expectations, scoring kernels, or off-truth log-likelihood ratios (`Δℓ`).
   Tier 1 never uses the true generating parameters, so no ground truth leaks before estimation.
   Methods that do not expose an explicit likelihood (such as latent-variable MCMC) or declared approximations skip Tier 1 cleanly.
2. **Tier 2 (`reference/tier2/`)** checks parameter, trajectory, nowcast, or score recovery across all valid paradigms, including MLE, Bayesian MCMC, latent augmentation, two-step deconvolution, chain-ladder, GAM, and non-parametric estimators.
   Reference values record exact dataset estimates and multi-paradigm calibrated bands alongside documented buggy negative-control signatures.

## Anti-Reward-Hacking Controls

Because fixtures are static committed files, Stage 3 combines structural and procedural safeguards.

- **Split directories**: `data/` holds only observable CSVs and qualitative regime metadata, while ground truth and bands live exclusively in `reference/tier2/`.
- **Pinned checksums**: Every `assets/fixtures/SHA256SUMS` file is verified by `shasum -a 256 -c SHA256SUMS`, and its own SHA-256 digest is pinned in the skill's `SKILL.md`.
- **Commit before reveal**: Users commit their standalone test script, prior specification, module path and git SHA, and blind estimates to `<domain>-analysis-log.md` before reading `reference/tier2/`.
- **Data-dominance prior audit**: Bayesian models refit under a second shifted generic prior to confirm the data, not the prior centre, drives the posterior.
- **Fresh-seed self-simulation and property checks**: Every domain includes an un-peekable fresh-seed simulation recovery or algebraic property check run on the user's own model.

See the [Fixture catalogue](@ref fixtures-catalogue) for every committed dataset and [Regenerating fixtures](@ref fixtures-generators) for maintainer Julia tooling.
