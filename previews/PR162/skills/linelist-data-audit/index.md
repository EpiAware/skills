# Linelist Data Audit and Cleaning

> - **Skill**: `linelist-data-audit`
>
> - **Description**: Guides method- and tool-neutral pre-modelling audit and cleaning of epidemiological linelists and surveillance extracts, covering data characterisation, date-order defects, duplicate vs vintage resolution, heaping, informative missingness, cleaning ledgers, and anonymisation. Use before fitting delay, nowcasting, or Rt models or sharing linelists. Do not use for fitting delay distributions (use delay-distribution), real-time nowcasting (use nowcasting), Rt estimation (use rt-estimation), or forecast scoring (use forecast-evaluation).
>
> - **Licence**: MIT
>
> - **Source**: [`skills/linelist-data-audit/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/linelist-data-audit/SKILL.md)
>
> - **Fixtures**: [Fixture catalogue](../../reference/fixture-catalogue.md) and [`skills/linelist-data-audit/assets/fixtures/`](https://github.com/EpiAware/skills/tree/main/skills/linelist-data-audit/assets/fixtures)
>
>

Follow stages 1 to 5 in order and record each completed stage in `data-audit-log.md` in the user's project before reading the next stage. Read only one reference file at a time.

## Sequential Stages
- Stage 1 (start here): [references/01-scope-and-characterisation.md](01-scope-and-characterisation.md)

- Stage 2 (after Stage 1 log entry): [references/02-defect-rules-and-ledger.md](02-defect-rules-and-ledger.md)

- Stage 3 (after Stage 2 log entry): [references/03-verify-canonical.md](03-verify-canonical.md)

- Stage 4 (after Stage 3 commit-before-reveal pass): [references/04-audit-clean-and-diagnose.md](04-audit-clean-and-diagnose.md)

- Stage 5 (after Stage 4 cleaning ledger and diagnostics): [references/05-report-and-handoff.md](05-report-and-handoff.md)

## On-Demand References
- Surveillance data defects and pitfalls: [references/data-defects-and-pitfalls.md](data-defects-and-pitfalls.md) (read during Stages 1 and 2)

- Auditable 12-item data-audit checklist: [references/audit-checklist.md](audit-checklist.md) (read during Stages 1 and 5)

- Clean-data and ledger handoff contracts: [references/handoff-contracts.md](handoff-contracts.md) (read during Stages 1 and 5)

- Fixture schemas and triggers (zero ground truth): [assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/linelist-data-audit/assets/fixtures/README.md) (read during Stage 2)

## Fast-Entry and Integrity Rules

If asked only to verify an audit script (Stage 3) or review a cleaning report (Stage 5), log Stage 1 and 2 prerequisites in `data-audit-log.md` first. Never inspect `assets/fixtures/reference/tier2/` before committing blind outputs to `data-audit-log.md`. Verify `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` and confirm `shasum -a 256 assets/fixtures/SHA256SUMS` matches `9a71ab12d3bf8f549142913264be718a2e1a87d6dd908f3d61abaa2e570da923`.
