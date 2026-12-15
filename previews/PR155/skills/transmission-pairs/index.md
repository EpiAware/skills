# Transmission-Pairs and Generation-Interval Estimation

> - **Skill**: `transmission-pairs`
>
> - **Description**: Estimates serial intervals, generation intervals, and presymptomatic fractions from transmission pairs, clusters, and trees with double interval censoring, negative serial intervals, direction uncertainty, and ambiguous infectors. Use when analysing infector-infectee pairs, contact-tracing clusters, or deriving generation intervals for Rt estimation. Do not use for single-delay linelists (use delay-distribution), Rt estimation, nowcasting, or forecast scoring.
>
> - **Licence**: MIT
>
> - **Source**: [`skills/transmission-pairs/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/transmission-pairs/SKILL.md)
>
> - **Fixtures**: [Fixture catalogue](../../reference/fixture-catalogue.md) and [`skills/transmission-pairs/assets/fixtures/`](https://github.com/EpiAware/skills/tree/main/skills/transmission-pairs/assets/fixtures)
>
>

This skill guides method- and tool-neutral estimation of serial intervals, generation intervals, and presymptomatic fractions grounded in Charniga et al. (2024, doi:10.1371/journal.pcbi.1012520) Table 3. Record each completed stage in `transmission-pairs-analysis-log.md` in the user's project directory. Follow the five stages in order and read only the current stage file plus any on-demand reference it triggers.

## Sequential Stages
1. Start here to define the estimand (intrinsic GI, realised GI, or SI) and audit pair or cluster data: [references/01-scope-and-audit.md](01-scope-and-audit.md).

2. Load after Stage 1 to specify doubly interval-censored, mixture, or joint deconvolution models, scaling, and fixtures: [references/02-specification-and-scaling.md](02-specification-and-scaling.md).

3. Load after Stage 2 to verify the isolated estimator against static fixtures `P1`–`P3` before real data: [references/03-verify-canonical.md](03-verify-canonical.md).

4. Load after Stage 3 to fit, run observed-scale posterior predictive checks, and run high-confidence sensitivity checks: [references/04-fit-and-diagnose.md](04-fit-and-diagnose.md).

5. Load after Stage 4 to complete the Charniga Table 3 checklist and export 1-indexed GI handoffs: [references/05-report-and-handoff.md](05-report-and-handoff.md).

## Fast-Entry Rule

If the user asks only to verify pair code (Stage 3) or audit reporting (Stage 5), record Stage 1–2 prerequisites (estimand, direction basis, censoring and truncation regime, and module path) in `transmission-pairs-analysis-log.md` first.

## On-Demand Reference Guides
- Load in Stages 1–4 for signed doubly interval-censored, multi-infector mixture, `SI = GI + IP_2 - IP_1`, and dynamical bias equations: [references/pair-methodology.md](pair-methodology.md).

- Load in Stage 3 before opening any CSV under `assets/fixtures/data/`: [assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/transmission-pairs/assets/fixtures/README.md).

- Load in Stage 5 to complete the auditable Charniga Table 3 checklist: [references/charniga-table3-checklist.md](charniga-table3-checklist.md).

- Load in Stage 5 when exporting 1-indexed `GI` PMFs and draws to `rt-estimation`: [references/gi-handoff-contract.md](gi-handoff-contract.md).

## Hard Guardrails
- Never inspect `assets/fixtures/reference/tier2/` before committing blind Stage 3 estimates to `transmission-pairs-analysis-log.md`.

- Always verify fixture integrity with `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` (expected `SHA256SUMS` SHA-256: `3164b5a7d6a70af48baa97e4d9da0d99d3cffb24b2224b0d1321d82d1bff127c`).

- Never discard, clamp, or re-order negative serial intervals by onset date, and never force a language or inference package on the user.
