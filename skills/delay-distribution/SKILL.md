---
name: delay-distribution
description: Estimates epidemiological delay distributions (incubation period, serial interval, onset-to-event) from linelist data with double interval censoring, right truncation, right censoring, and growth-rate effects. Use when auditing delay data, specifying or verifying delay models in any language or inference method, fitting delay distributions, or reporting per Charniga et al. (2024). Do not use for time-varying reproduction number (Rt) estimation, reporting-triangle nowcasting, or forecast scoring.
---

# Delay Distribution Estimation

This skill guides tool- and method-neutral delay estimation grounded in Charniga et al. (2024, doi:10.1371/journal.pcbi.1012520).
Every stage writes auditable outputs to `delay-analysis-log.md` in the user's project directory.
Follow the five stages in strict order and read only the current stage file plus the reference files its triggers request.

## Sequential Stages

1. Start here to define the estimand, audit linelist data, and classify biases: [references/01-scope-and-audit.md](references/01-scope-and-audit.md).
2. Load after Stage 01 exits to specify the latent delay, observation model, scaling, and fixture list: [references/02-specification-and-scaling.md](references/02-specification-and-scaling.md).
3. Load after Stage 02 exits to verify the isolated delay module against static canonical fixtures before touching real data: [references/03-verify-canonical.md](references/03-verify-canonical.md).
4. Load after Stage 03 exits to run prior-predictive checks, fit, diagnose, and compare families on real data: [references/04-fit-and-diagnose.md](references/04-fit-and-diagnose.md).
5. Load after Stage 04 exits to complete the Charniga checklist and export downstream delay outputs: [references/05-report-and-handoff.md](references/05-report-and-handoff.md).

## Fast-Entry Rule

If the user asks only to verify existing delay code or audit reporting, enter at Stage 03 or Stage 05 after recording the Stage 01–02 prerequisites in `delay-analysis-log.md`.
Those prerequisites are the estimand, ascertainment direction, censoring and truncation regime, candidate families, and module path.

## On-Demand Reference Guides

- Load during Stage 01 when classifying censoring, truncation, or dynamical bias: [references/bias-decision-tree.md](references/bias-decision-tree.md).
- Load during Stage 02 or Stage 04 when checking parameter conversions, operation ordering, Jacobians, priors, or PPCs: [references/modelling-pitfalls.md](references/modelling-pitfalls.md).
- Load during Stage 03 before opening any CSV under `assets/fixtures/data/`: [assets/fixtures/README.md](assets/fixtures/README.md).
- Load during Stage 05 to produce the auditable Charniga Tables 2 and 3 review: [references/charniga-checklist.md](references/charniga-checklist.md).
- Load during Stage 05 when exporting PMFs, CDFs, or posterior draws to Rt or nowcasting pipelines: [references/downstream-handoff.md](references/downstream-handoff.md).
- Load only if the user has not chosen a stack, asks for tool options, or explicitly opts into EpiAware Julia packages: [references/epiaware-tools.md](references/epiaware-tools.md).

## Hard Guardrails

- Never open `assets/fixtures/reference/tier2/` before committing your Stage 03 blind fit outputs to git and `delay-analysis-log.md`.
- Always verify fixture integrity with `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` (expected `SHA256SUMS` SHA-256: `ee81eaf22507325b62bb22b95abaa0af0bf8da5107d0dfcad09d56715d10c0e8`).
- Never force a language, package, or inference algorithm on the user.
