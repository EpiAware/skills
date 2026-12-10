# [Verification Architecture](@id fixtures-overview)

This page explains how `EpiAware/skills` structures progressive-disclosure skills and verifies epidemiological models against static canonical fixtures.
Browse individual datasets in the [Fixture catalogue](@ref fixtures-catalogue), or see the [Developer overview](@ref developer-overview) for maintainer regeneration commands.

## Progressive-Disclosure Skill Design

Every modelling skill keeps a short router in `skills/<domain>/SKILL.md` (at or below 50 lines) paired with one-level-deep stage guides in `references/`.
No nested `SKILL.md` files exist, preventing out-of-order triggering across Claude Code, Antigravity, and `agentskills.io` clients.
An analysis log (`<domain>-analysis-log.md`) in the user's workspace records each completed stage so stage ordering holds across every client.
Core modelling skills stay strictly neutral across languages and inference tools, pointing opt-in EpiAware users to the standalone `epiaware-packages` skill.

## Two-Tier Verification Protocol

Every modelling skill ships a compact suite of static CSV and JSON fixtures under `skills/<domain>/assets/fixtures/`.
Skill users run their own estimator in their own language and test runner against these plain files, with zero Julia or Python dependency at user runtime.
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

## Schema Versioning, Releases, and Seed Rotation

Every fixture `data/manifest.json`, `reference/tier1/*.json`, and `reference/tier2/*.json` stamps `"fixture_schema_version": "1.0"`, validated across all skills by `lint_skills_repo`.
Backwards-compatible field additions bump the minor version (`1.1`), whereas breaking structural changes bump the major version (`2.0`).

Tagged releases (`vX.Y.Z`) publish immutable per-skill `.tar.gz` fixture archives, an all-skills bundle, and `SHA256SUMS.release` via `.github/workflows/release-fixtures.yml`.
User CI pipelines can download a tagged archive and verify `SHA256SUMS.release` plus the per-skill `SHA256SUMS` digest pinned in `SKILL.md`.

Because committed fixtures are public, maintainers rotate dataset seeds annually or on major releases using the Julia script `dev/rotate_seeds.jl`.
Run `julia --project=. dev/rotate_seeds.jl --salt <int> --dry-run` to preview rotated fixtures, re-verify negative controls and checksums, and check `SKILL.md` pin updates before committing without `--dry-run`.

See the [Fixture catalogue](@ref fixtures-catalogue) for every committed dataset and [Regenerate and calibrate fixtures](@ref developer-fixtures) for maintainer tooling.
