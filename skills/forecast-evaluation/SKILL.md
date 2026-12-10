---
name: forecast-evaluation
description: >-
  Guides method- and tool-neutral epidemiological forecast and nowcast evaluation across visual criticism, multivariate scoring, calibration, and collective relative comparisons.
  Use when the user wants to evaluate, score, or compare probabilistic forecasts or nowcasts in any language or tooling stack.
  Do not use for fitting delay distributions, estimating reproduction numbers, or building nowcasting models.
license: MIT
---

# Forecast Evaluation

Follow stages 1 to 5 in order and append each exit gate to `evaluation-analysis-log.md` in the user's project before reading the next stage.
Read only one reference file at a time.

## Sequential Stages

- Stage 1 (start here): [references/01-scope-and-audit.md](references/01-scope-and-audit.md)
- Stage 2 (after Stage 1 log entry): [references/02-visual-criticism-and-scaling.md](references/02-visual-criticism-and-scaling.md)
- Stage 3 (after Stage 2 log entry): [references/03-verify-canonical.md](references/03-verify-canonical.md)
- Stage 4 (after Stage 3 commit-before-reveal pass): [references/04-score-and-diagnose.md](references/04-score-and-diagnose.md)
- Stage 5 (after Stage 4 scoring and vintage checks): [references/05-report-and-handoff.md](references/05-report-and-handoff.md)

## On-Demand References

- Mandatory Stage 02 visual gate: [references/visualisation-checklist.md](references/visualisation-checklist.md) (read during Stage 2 before computing aggregate scores)
- Scoring and bootstrap guide: [references/scoring-guide.md](references/scoring-guide.md) (read during Stages 2, 3, and 4)
- Auditable reporting checklist: [references/evaluation-checklist.md](references/evaluation-checklist.md) (read during Stages 1 and 5)
- Optional EpiAware Julia packages: [references/epiaware-tools.md](references/epiaware-tools.md) (read only if the user asks for tool options or chooses EpiAware)

## Fast-Entry and Blindness Rules

If the user asks only to verify scoring code (Stage 3) or audit reporting (Stage 5), record the Stage 1 and 2 prerequisites in `evaluation-analysis-log.md` first.
Never inspect `assets/fixtures/reference/tier2/` before committing blind estimates to `evaluation-analysis-log.md`.
