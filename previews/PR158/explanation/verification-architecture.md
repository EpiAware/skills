# Verification Architecture

`EpiAware/skills` pairs progressive-disclosure modelling skills with static canonical fixtures so any model can be checked in any language without a Julia or Python runtime. Browse individual datasets in the [Fixture catalogue](/reference/fixture-catalogue#fixtures-catalogue), or see the [Developer overview](/developer/index#developer-overview) for regeneration commands.

## Progressive-Disclosure Skill Lifecycle

![Progressive-disclosure skill lifecycle showing SKILL.md routing through Stages 1 to 5 into the workspace analysis log, with an opt-in epiaware-packages side-path.](../assets/skill-lifecycle.svg)

Each modelling skill keeps a short router in `skills/<domain>/SKILL.md` (at or below 50 lines) and one-level-deep stage guides in `references/`. No nested `SKILL.md` files exist, so clients never trigger out-of-order sub-skills. Each completed stage is logged in `<domain>-analysis-log.md` to preserve stage order across Claude Code, Antigravity, and `agentskills.io` clients. Core skills stay neutral across languages and tools, with optional EpiAware guidance isolated in `epiaware-packages`.

## Two-Tier Verification and Anti-Reward-Hacking

![Two-tier verification and commit-before-reveal protocol separating blind data and user fitting from Tier 1 deterministic operator checks and Tier 2 multi-paradigm statistical recovery.](../assets/two-tier-verification.svg)

Observable inputs live in `assets/fixtures/data/`, while reference truth and bands live in `reference/tier1/` and `reference/tier2/`. Before opening `reference/tier2/`, users verify `SHA256SUMS` against the digest pinned in `SKILL.md`, run their estimator blind, and commit the script, module path, git SHA, priors, and blind estimates to `<domain>-analysis-log.md`. Tier 1 checks deterministic operators and off-truth log-likelihood ratios (`Δℓ`) without exposing generating parameters, while Tier 2 checks recovery across valid paradigms alongside buggy negative-control signatures. Shifted-prior refits and fresh-seed self-simulation checks catch prior dominance and overfitting even though committed fixtures are public.

## Schema Versioning, Releases, and Seed Rotation

| Mechanism       | Source of truth                                                | Purpose                                                                                                         |
|:--------------- |:-------------------------------------------------------------- |:--------------------------------------------------------------------------------------------------------------- |
| Schema stamp    | `"fixture_schema_version": "1.0"` in every fixture JSON        | Validated by `lint_skills_repo`; minor bumps add fields, major bumps change structure                           |
| Tagged releases | `.github/workflows/release-fixtures.yml` (`vX.Y.Z`)            | Publishes immutable per-skill `.tar.gz` archives, an all-skills bundle, and `SHA256SUMS.release`                |
| Seed rotation   | `julia --project=. dev/rotate_seeds.jl --salt <int> --dry-run` | Rotates dataset seeds annually or on major releases, re-verifies negative controls, and updates `SKILL.md` pins |

See the [Fixture catalogue](/reference/fixture-catalogue#fixtures-catalogue) for every committed dataset and [Regenerate and calibrate fixtures](/developer/index#developer-fixtures) for maintainer tooling.
