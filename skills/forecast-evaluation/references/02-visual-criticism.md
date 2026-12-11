# Stage 2: Mandatory Multi-Angle Visual Criticism

Prerequisite: `## Stage 1` in `evaluation-analysis-log.md` with evaluation truth cutoff and vintage filter defined.
Inspect predictive plots across scales, vintages, and facets before computing summary score tables, following [visualisation-checklist.md](visualisation-checklist.md).
If the user opts into EpiAware Julia scoring tools, load `epiaware-packages` (`scoring-rules.md`) or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages).

## Steps

1. Plot predictive fans following the no-median credible-ribbon and thinned trajectory-draw convention in `rt-estimation` Stage 5 against both as-of-origin data (dashed or grey) and matured or common-vintage observations (solid black or red).
   Omit trajectory draws only for quantile-only hub submissions where sample paths are unavailable.
   Mark each origin with a vertical reference line and shade periods that were still maturing at the origin.
2. Render every fan and interval figure on both the natural scale and the `log(y + 1)` scale.
   Cap the natural vertical axis near the 90th to 99th predictive upper bound so extreme tails do not flatten the series.
   Use the `log(y + 1)` view to expose exponential growth errors and small-location surges.
3. Facet plots across horizons (including fixed-horizon trajectories over calendar time), locations or strata, and origins spanning distinct origin-defined activity regimes.
4. Inspect raw sample trajectories alongside observed paths to distinguish coherent multi-step paths from jagged independent draws.
5. Check automated plausibility flags relative to origin-time levels and inspect any flagged origin visually.
6. Record qualitative failure modes such as turning-point lag, systematic over- or under-prediction, interval collapse or explosion, and weekend or holiday artefacts.

Log `## Stage 2` in `evaluation-analysis-log.md` with rendered figure paths and visual criticism notes, then open [03-verify-canonical.md](03-verify-canonical.md).
