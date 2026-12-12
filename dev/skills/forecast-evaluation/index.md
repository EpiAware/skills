# Forecast Evaluation

> - **Skill**: `forecast-evaluation`
>
> - **Description**: Guides method- and tool-neutral probabilistic forecast and nowcast evaluation from vintage scoping and multi-scale visual criticism through canonical verification, multivariate trajectory scoring, collective relative scores, and checklist reporting. Use when evaluating, comparing, or visualising epidemiological forecasts or nowcasts in any language, directly or after rt-estimation or nowcasting. Do not use for fitting delay distributions, estimating Rt, or building nowcast models.
>
> - **Licence**: MIT
>
> - **Source**: [`skills/forecast-evaluation/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/forecast-evaluation/SKILL.md)
>
> - **Fixtures**: [Fixture catalogue](../../reference/fixture-catalogue.md) and [`skills/forecast-evaluation/assets/fixtures/`](https://github.com/EpiAware/skills/tree/main/skills/forecast-evaluation/assets/fixtures)
>
>

Follow Stages 1 to 5 in order and append each stage summary to `evaluation-analysis-log.md` in the user's project before reading the next stage. Read only one reference file at a time.

## Sequential Stages
- Stage 1 (start here): [references/01-scope-and-audit.md](01-scope-and-audit.md)

- Stage 2 (after Stage 1 log entry): [references/02-visual-criticism.md](02-visual-criticism.md)

- Stage 3 (after Stage 2 visual findings): [references/03-verify-canonical.md](03-verify-canonical.md)

- Stage 4 (after Stage 3 commit-before-reveal pass): [references/04-score-and-compare.md](04-score-and-compare.md)

- Stage 5 (after Stage 4 scoring and calibration): [references/05-report-and-handoff.md](05-report-and-handoff.md)

## On-Demand References
- Visualisation gallery and plot checks: [references/visualisation-checklist.md](visualisation-checklist.md) (read during Stage 2)

- Scoring formulae and pitfalls: [references/scoring-guide.md](scoring-guide.md) (read during Stages 3 and 4)

- Evaluation reporting checklist: [references/evaluation-checklist.md](evaluation-checklist.md) (read during Stages 1 and 5)

- Canonical static fixtures: [assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/forecast-evaluation/assets/fixtures/README.md) (read during Stage 3, verify `assets/fixtures/SHA256SUMS` digest `be22e06d6d74807be9cbc35e58959cd8c5ab3e8a8081c71584e8b156c299ee41`, then run `shasum -a 256 -c assets/fixtures/SHA256SUMS`)

## Fast-Entry Rule

If the user asks only to verify scoring code (Stage 3) or audit an evaluation report (Stage 5), record the Stage 1 target schema, truth cutoff, and baseline in `evaluation-analysis-log.md` first. Never inspect `assets/fixtures/reference/tier2/` before committing blind fixture outputs to `evaluation-analysis-log.md`.
