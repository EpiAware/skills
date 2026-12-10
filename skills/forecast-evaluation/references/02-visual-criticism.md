---
stage: 2
requires: evaluation-analysis-log.md#stage-1
produces: evaluation-analysis-log.md#stage-2
next: references/03-verify-canonical.md
---

# Stage 2: Mandatory Multi-Angle Visual Criticism

Inspect predictive plots across scales, vintages, and facets before computing summary score tables.
Read [references/visualisation-checklist.md](visualisation-checklist.md) for concrete plot specifications.
If the user chooses EpiAware Julia packages for scoring or plotting helpers, load the `epiaware-packages` skill (or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Entry Gate

Confirm Stage 1 is logged in `evaluation-analysis-log.md`.
Stop if the evaluation truth cutoff or vintage filter is still undefined.

## Steps

1. Plot predictive fans following the no-median credible-ribbon and thinned trajectory-draw convention in `rt-estimation` Stage 05 against both data as of the origin cutoff (dashed or grey) and matured or common-vintage observations (solid black or red).
   Omit trajectory draws only for quantile-only hub submissions where sample paths are unavailable.
   Mark each origin with a vertical reference line and shade periods that were still maturing at the origin.
2. Render every fan and interval figure on both the natural scale and the `log(y + 1)` scale.
   Cap the natural vertical axis near the 90th to 99th predictive upper bound so extreme tails do not flatten the series.
   Use the `log(y + 1)` view to expose exponential growth errors and small-location surges.
3. Facet plots across horizons (including fixed-horizon trajectories over calendar time to expose turning-point lag), locations or strata (national alongside subnational or age groups), and forecast origins spanning distinct origin-defined activity regimes.
4. Inspect raw sample trajectories alongside observed paths to distinguish coherent multi-step paths from jagged independent draws.
5. Check automated plausibility flags relative to the origin-time level (collapses or blow-ups) and inspect any flagged origin visually.
6. Record qualitative failure modes (turning-point lag, systematic over- or under-prediction, interval collapse or explosion, and weekend or holiday artefacts).

## Exit Gate

Append the rendered figure paths and visual criticism notes to `evaluation-analysis-log.md`.
Proceed to [references/03-verify-canonical.md](03-verify-canonical.md).
