# Probabilistic Epidemic Forecasting

> - **Skill**: `epidemic-forecasting`
>
> - **Description**: Guides method- and tool-neutral multi-horizon probabilistic epidemic forecasting from vintage-locked surveillance data, covering historical-versus-forward separation, joint trajectory generation, canonical fixture verification, diagnostics, and handoff. Use when producing or auditing probabilistic epidemic forecasts in any language or model class. Do not use for standalone linelist delay estimation, standalone reporting-triangle nowcasting, retrospective-only Rt estimation, or standalone forecast scoring.
>
> - **Licence**: MIT
>
> - **Source**: [`skills/epidemic-forecasting/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/epidemic-forecasting/SKILL.md)
>
> - **Fixtures**: [Fixture catalogue](../../reference/fixture-catalogue.md) and [`skills/epidemic-forecasting/assets/fixtures/`](https://github.com/EpiAware/skills/tree/main/skills/epidemic-forecasting/assets/fixtures)
>
>

Follow stages 1 to 5 in order and record each completed stage in `forecast-analysis-log.md` in the user's project before reading the next stage. Read only one reference file at a time.

## Sequential Stages
- Stage 1 (start here): [references/01-scope-and-audit.md](01-scope-and-audit.md)

- Stage 2 (after Stage 1 log entry): [references/02-specification-and-scaling.md](02-specification-and-scaling.md)

- Stage 3 (after Stage 2 log entry): [references/03-verify-canonical.md](03-verify-canonical.md)

- Stage 4 (after Stage 3 commit-before-reveal pass): [references/04-fit-and-diagnose.md](04-fit-and-diagnose.md)

- Stage 5 (after Stage 4 diagnostics and backtests): [references/05-report-and-handoff.md](05-report-and-handoff.md)

## On-Demand References
- Forecasting failure modes: [references/forecasting-pitfalls.md](forecasting-pitfalls.md) (read during Stages 1 and 2)

- Auditable checklist: [references/forecasting-checklist.md](forecasting-checklist.md) (read during Stages 1 and 5)

- Canonical static fixtures: [assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/epidemic-forecasting/assets/fixtures/README.md) (read during Stage 2, zero ground truth)

## Fast-Entry Rule and Integrity

If the user asks only to verify forecasting code (Stage 3) or audit a report (Stage 5), log the Stage 1 and 2 prerequisites (targets, horizons, origin vintage, model family, and triggered fixtures) in `forecast-analysis-log.md` first. Never inspect `assets/fixtures/reference/tier2/` before committing blind Stage 3 forecasts to `forecast-analysis-log.md`. Before Stage 3, check that `shasum -a 256 assets/fixtures/SHA256SUMS` matches `87e1cb705e8e436ac71e1b98a339229344122af077f1e92ab3082fded3bef6a9` and run `shasum -a 256 -c SHA256SUMS` inside `skills/epidemic-forecasting/assets/fixtures/`.
