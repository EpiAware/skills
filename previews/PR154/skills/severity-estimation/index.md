# Real-Time Severity Estimation (CFR, HFR, and IFR)

> - **Skill**: `severity-estimation`
>
> - **Description**: Guides method- and tool-neutral real-time epidemiological severity estimation (CFR, HFR, IFR) from aggregate case-death series, competing-risks linelists, and age- or risk-stratified surveillance data. Use when adjusting fatality ratios for onset-to-death delays, right censoring, competing death versus recovery outcomes, or sparse strata in any language. Do not use for standalone linelist delay fitting (use delay-distribution), Rt estimation (use rt-estimation), reporting-triangle nowcasting (use nowcasting), or standalone forecast scoring (use forecast-evaluation).
>
> - **Licence**: MIT
>
> - **Source**: [`skills/severity-estimation/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/severity-estimation/SKILL.md)
>
> - **Fixtures**: [Fixture catalogue](../../reference/fixture-catalogue.md) and [`skills/severity-estimation/assets/fixtures/`](https://github.com/EpiAware/skills/tree/main/skills/severity-estimation/assets/fixtures)
>
>

Follow stages 1 to 5 in order and log each completed stage in `severity-analysis-log.md` in the user's project before reading the next stage. Read only one reference file at a time.

## Sequential Stages
- Stage 1 (start here): [references/01-scope-and-audit.md](01-scope-and-audit.md)

- Stage 2 (after Stage 1 log entry): [references/02-specification-and-scaling.md](02-specification-and-scaling.md)

- Stage 3 (after Stage 2 log entry): [references/03-verify-canonical.md](03-verify-canonical.md)

- Stage 4 (after Stage 3 commit-before-reveal pass): [references/04-fit-and-diagnose.md](04-fit-and-diagnose.md)

- Stage 5 (after Stage 4 diagnostics and posterior predictive checks): [references/05-report-and-handoff.md](05-report-and-handoff.md)

## On-Demand References
- Severity bias formulae and pitfalls: [references/severity-pitfalls.md](severity-pitfalls.md) (read during Stages 1 and 2)

- Auditable severity checklist: [references/severity-checklist.md](severity-checklist.md) (read during Stages 1 and 5)

- Canonical static fixtures: [assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/severity-estimation/assets/fixtures/README.md) (read during Stage 2, zero ground truth)

## Fast-Entry and Fixture Integrity

If the user asks only to verify existing severity code (Stage 3) or audit reporting (Stage 5), record the Stage 1 and 2 prerequisites (estimand, denominator, censoring regime, delay source, and triggered fixtures) in `severity-analysis-log.md` first. Never inspect `assets/fixtures/reference/tier2/` before committing blind Stage 3 fits to `severity-analysis-log.md`. Before Stage 3, verify `shasum -a 256 assets/fixtures/SHA256SUMS` matches `ecff90838197f56b2bae0f56f2507b8b41e2d6521788fb5cb70f37848f6161f0` and run `shasum -a 256 -c SHA256SUMS` inside `skills/severity-estimation/assets/fixtures/`.
