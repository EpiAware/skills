# Scoring Rules, Calibration, and Relative Comparison Guide

All scoring rules in this skill follow the negatively oriented lower-is-better convention.

## Joint vs Marginal Proper Scoring Rules

- **Energy score (`es`)**: evaluates joint forecast trajectories `X` (`d x m`) against `d`-dimensional observations `y` by balancing accuracy and ensemble spread.
- **Variogram score (`vs`)**: targets pairwise differences `|y_k - y_l|^p` (`p = 0.5` standard, `p = 1.0` sensitivity) and catches miscalibrated temporal correlation across horizons even when marginal scores are identical.
- **CRPS (`crps`)**: evaluates univariate sample ensembles per target and horizon; matches `es` when `d = 1`.
- **WIS (`wis`)**: evaluates central interval and median quantile grids; equals `2 * mean(quantile_score)` across a symmetric quantile grid.
- **Multi-scale evaluation**: compute scores on both the natural scale and `log(y + 1)` (`log1p`), because natural scores weight high-count peaks heavily whereas `log1p` weights relative multiplicative accuracy across low and high counts.

## EDF vs Fair Sample Conventions

- **EDF (`crps` / `es`)**: normalises the pairwise ensemble spread term by `1 / (2 * m^2)`, matching standard empirical distribution function scoring.
- **Fair (`crps_fair` / `es_fair`)**: normalises the pairwise ensemble spread term by `1 / (2 * m * (m - 1))`, removing finite-ensemble downward bias in the spread penalty when comparing ensembles of different sizes `m`.
- Declare which convention is used before scoring and never mix `EDF` and `fair` numbers inside the same comparison table.

## Calibration and Bias Diagnostics

- **Empirical coverage**: check observed hit rates for central `50%` and `90%` intervals across horizons and locations.
- **Czado non-randomised PIT**: for count or discrete forecasts with CDF `F`, distribute each target uniformly across `[F(y - 1), F(y)]` into `10` bins; U-shaped histograms show underdispersion, humped histograms show overdispersion, and skewed histograms show location bias.
- **Funk et al. (2019) bias**: compute `B = 1 - (F(y) + F(y - 1))` averaged across targets (`B` in `[-1, 1]`), where positive values indicate systematic over-prediction and negative values indicate under-prediction.

## Collective Relative Scores and Uncertainty

- **Average first, then normalise**: compute `mean(score_model) / mean(score_baseline)` over the exact matched target set shared by both models.
- **Avoid pointwise ratio averages**: averaging pointwise ratios `mean(score_model / score_baseline)` distorts incentives by rewarding tiny absolute gains on low-score targets over large misses on high-score targets (Pohle et al. 2026).
- **Hub pairwise tournaments**: pairwise tournament ratios of mean scores over matched target subsets remain valid because each pairwise ratio normalises mean scores rather than averaging pointwise ratios.
- **Paired per-target block bootstrap**: compute paired differences `score_model - score_baseline`, average within each forecast `origin`, and run a circular block bootstrap over origins so temporal autocorrelation across overlapping horizons is preserved.
