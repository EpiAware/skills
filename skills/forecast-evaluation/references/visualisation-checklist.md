# Visual Criticism Checklist (Mandatory Stage 02 Gate)

Complete every visual check below before computing aggregate scoring tables or model rankings.

## Required Plot Views

1. **Dual-scale predictive fans**: plot median and central `50%` and `90%` intervals on both the natural scale (`y`) and the `log(y + 1)` (`log1p`) scale so peak-magnitude errors and low-count multiplicative errors are both visible.
2. **Sample trajectories**: overlay individual ensemble member paths alongside quantile ribbons whenever sample draws exist, because marginal fans hide jagged or temporally uncorrelated trajectories.
3. **Dual-vintage observations**: plot forecasts against both as-of-origin (`y_as_of_origin`, initial or unrevised observations at issue time) and matured (`y_matured`, settled observations after reporting updates) observations.
4. **Multi-angle faceting**: facet views by forecast horizon, location, and any pre-specified origin-available phase (such as early growth, peak, or decline determined strictly from information available at forecast origin).

## Non-Negotiable Visual Safeguards

- **Avoid the forecaster's dilemma (Lerch et al. 2017)**: never condition evaluation subsets on extreme realised outcomes (`y > threshold`), because subsetting on ex-post extremes rewards hedging and invalidates proper scoring rules.
- **Ban model-dependent interim targets**: never evaluate competing models against a latent estimate, smoothed curve, or nowcast produced by one candidate model as if it were observed data.
- **Inspect missingness visually**: mark missing origins or omitted surge windows explicitly on timeline facets before normalising or averaging scores.
