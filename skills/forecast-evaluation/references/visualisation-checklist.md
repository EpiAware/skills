# Multi-Angle Visualisation Checklist

Visual criticism precedes scoring so structural bugs, vintage mismatches, and tail pathologies surface immediately.

## Mandatory Plot Views

1. **Origin-level fan and trajectory overlay.**
   Plot nested credible ribbons with no median line and faint thinned sample paths following `rt-estimation` Stage 05, omitting trajectory draws only for quantile-only hub submissions.
   Overlay both the data as of the origin cutoff (dashed or grey) and the matured or common-vintage observations (solid black or red).
   Draw a vertical reference line at the origin date and shade dates that were still maturing at that origin.
2. **Natural and `log(y + 1)` views side by side.**
   Cap the natural-scale vertical axis near the 90th or 99th predictive upper bound so one extreme upper tail does not compress the series.
   Pair it with a `log(y + 1)` plot so exponential growth errors and low-count locations remain visible.
3. **Fixed-horizon trajectories over calendar time.**
   Plot nowcasts or forecasts at selected fixed horizons (for example `h = 0`, `-7`, `+1`, `+4`) across origins to expose turning-point lag and systematic phase shift.
4. **Stratified facets by location and origin-defined activity regime.**
   Facet national aggregates alongside subnational units or age groups, and inspect origins across rising, high-activity, declining, and low-count regimes defined strictly at the origin.
   Never group panels by realised peaks for formal scoring (forecaster's dilemma, Lerch et al. 2017).
5. **Trajectory-cloud coherence check.**
   Plot raw sample paths against the observed trajectory on multi-step windows to verify that paths are temporally coherent rather than jagged independent draws.
6. **Score trajectories aligned with the epidemic curve.**
   Stack per-origin score lines directly above the observed epidemic curve, and use stacked score-decomposition bars (overprediction, dispersion, underprediction) across models and strata.
7. **Plausibility anomaly flags.**
   Compute origin-time recent level $L$ and recent maximum $M$, then inspect every flagged forecast visually.
   Flag collapses where $q_{50} \le L / 3$ with $L \ge 3$.
   Flag blow-ups where $q_{50} > 3 M$ with $q_{50} - M \ge 5$, or where $q_{95} > 10 M$ with $q_{95} - M \ge 20$.
