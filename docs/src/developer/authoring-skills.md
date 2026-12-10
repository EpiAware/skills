# [Authoring Skills and v1.0 Governance](@id developer-authoring-skills)

This guide sets out the community authoring rubric, fixture calibration bar, review gates, and semantic versioning rules for contributing skills to `EpiAware/skills`.
Read [templates/domain-skill/README.md](https://github.com/EpiAware/skills/blob/main/templates/domain-skill/README.md) alongside this page before creating a new skill directory.

## Authoring Rubric

Every submitted domain skill must satisfy five non-negotiable standards before merge.

### 1. Literature Grounding and Licensing

- Ground every modelling rule and checklist item in open-access (CC0, CC-BY, or public-domain) literature with self-contained offline summaries inside `references/`.
- Verify every cited DOI, arXiv identifier, or public repository URL live before opening a pull request, and never link private repositories or paste proprietary text.
- Record concrete equations, failure modes, and boundary caveats instead of name-dropping papers without operational guidance.

### 2. Progressive Disclosure and Portability

- Keep `skills/<domain>/SKILL.md` at or below 50 lines with portable `agentskills.io` YAML frontmatter (`name`, `description`, `license`, plus optional `compatibility`, `metadata`, or `allowed-tools`; never `disable-model-invocation` or `user-invocable`).
- Keep `name + description` at or below 650 characters, written in the third person with explicit negative triggers ("Do not use for...").
- Place stage guides one level deep in `references/` (at or below 80 lines per stage), link every reference file from `SKILL.md` with explicit read triggers, and never place nested `SKILL.md` files inside `references/`.
- Enforce stage ordering across clients through `<domain>-analysis-log.md` in the user's workspace.

### 3. Method and Tool Neutrality

- Keep all five core stages 100% language-, package-, and inference-neutral with zero Julia or Python runtime requirement for skill users.
- Keep package API tables out of domain skills; point opt-in EpiAware users to the standalone `epiaware-packages` skill in Stages 2 and 4.
- Evaluate algorithmic and statistical scaling across cases, horizons, lags, and strata without raw wall-clock micro-benchmarks.

### 4. Fixture Calibration Bar (50-Seed Multi-Paradigm)

- Ship compact, deterministic static CSV and JSON fixtures generated in pure Julia under `src/fixtures/` (zero Python files) with a `SHA256SUMS` manifest pinned in `SKILL.md`.
- Separate observable `data/` and off-truth `reference/tier1/` checks from held-out `reference/tier2/` expectations with automated leak-detection tests preventing Tier 2 values from appearing in visible prose or data.
- Calibrate Tier 2 tolerance bands across a 50-seed multi-paradigm sweep achieving at least a 95% joint valid pass rate across distinct modelling paradigms, alongside explicit negative controls that fail cleanly.

### 5. Automated QA and Domain Review

- Follow UK English, one sentence per line, at most 40 words per sentence, and zero banned filler words, verified with `EpiAwarePackageTools.test_readme_prose` and `EpiAwareSkills.lint_skills_repo()`.
- Keep `Pkg.test()` 100% offline-safe and Windows-safe (normalising relative paths to POSIX `/` separators).
- Pass automated CI (`Test`, `downgrade-compat`, `Documenter`, `pre-commit`) plus both standards and domain-expert review before merge.

## Semantic Versioning and v1.0.0 Governance

Ahead of and following `v1.0.0`, `EpiAware/skills` applies semantic versioning jointly to shipped skills, manifests, and fixture schemas.

- **Major (`X.0.0`)**: breaking fixture CSV/JSON schema changes, breaking cross-skill handoff column or field renames or removals, or removing a shipped skill.
- **Minor (`X.Y.0`)**: adding a new skill, adding optional fixtures or additive non-breaking handoff fields, or extending evaluation checks without invalidating existing valid implementations.
- **Patch (`X.Y.Z`)**: prose clarifications, verified DOI updates, typo fixes, or bug fixes that preserve existing fixture and handoff schemas.

### Deprecation Policy

- Announce any deprecated skill, fixture, or handoff field at least one minor release before removal.
- Document the replacement path in release notes and in the deprecated skill's `SKILL.md` router during the deprecation window.
- Keep `plugin.json`, `.claude-plugin/marketplace.json`, and `Project.toml` versions synchronised on every release.
