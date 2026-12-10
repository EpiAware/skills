---
name: nowcasting
description: >-
  Guides method- and tool-neutral real-time epidemiological nowcasting from right-truncated reporting triangles, covering triangle auditing, delay conditioning, canonical fixture verification, diagnostics, and handoff.
  Use when estimating completed counts from incomplete recent surveillance reports in any language or inference method.
  Do not use for standalone linelist delay estimation, standalone reproduction-number estimation, or standalone forecast scoring.
license: MIT
---

# Real-Time Nowcasting

Follow stages 1 to 5 in order and append each exit gate to `nowcast-analysis-log.md` in the user's project before reading the next stage.
Read only one reference file at a time.

## Sequential Stages

- Stage 1 (start here): [references/01-scope-and-audit.md](references/01-scope-and-audit.md)
- Stage 2 (after Stage 1 log entry): [references/02-specification-and-scaling.md](references/02-specification-and-scaling.md)
- Stage 3 (after Stage 2 log entry): [references/03-verify-canonical.md](references/03-verify-canonical.md)
- Stage 4 (after Stage 3 commit-before-reveal pass): [references/04-fit-and-diagnose.md](references/04-fit-and-diagnose.md)
- Stage 5 (after Stage 4 diagnostics and PPCs): [references/05-report-and-handoff.md](references/05-report-and-handoff.md)

## On-Demand References

- Reporting-triangle pitfalls: [references/nowcasting-pitfalls.md](references/nowcasting-pitfalls.md) (read during Stages 1 and 2)
- Auditable checklist: [references/nowcasting-checklist.md](references/nowcasting-checklist.md) (read during Stages 1 and 5)
- Upstream and downstream handoffs: [references/handoff-contracts.md](references/handoff-contracts.md) (read during Stages 1, 4, and 5)
- Optional EpiAware Julia packages: [references/epiaware-tools.md](references/epiaware-tools.md) (read only if the user asks for tool options or chooses EpiAware)

## Fast-Entry Rule

If the user asks only to verify existing nowcasting code (Stage 3) or audit reporting (Stage 5), record the Stage 1 and 2 prerequisites (estimand, maximum delay `D`, reporting regime, model family, and triggered fixtures) in `nowcast-analysis-log.md` first.
Never inspect `assets/fixtures/reference/tier2/` before committing blind estimates to `nowcast-analysis-log.md`.
Fixture manifest digest (`SHA256SUMS`): `5688c9524d1e0fc09e4ef157c15b98d4d094711d4879ea942c162c4185f489f5`.
