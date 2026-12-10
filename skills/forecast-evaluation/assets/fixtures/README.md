# Forecast Evaluation Canonical Fixtures

This directory holds static CSV and JSON fixtures for verifying forecast scoring, calibration, relative scoring, and vintage discipline.

## Contents

- `data/manifest.json`: Scenario metadata, quantile grid, and scoring conventions.
- `data/E0_*.csv`: Single `4 x 20` ensemble matrix, `7`-level quantile table, and three observation vectors.
- `data/E1a_*.csv` and `data/E1b_*.csv`: Trajectory correlation and natural-versus-`log1p` scale-reversal ensembles.
- `data/E2_*.csv`: Multi-origin ensemble forecasts demonstrating collective relative scores, pointwise ratio traps, unmatched targets, and origin-block bootstrapping.
- `data/E3_*.csv`: Calibration ensembles (`model_calibrated`, `model_underdispersed`, `model_biased_high`) and vintage observations (`y_as_of_origin`, `y_matured`).
- `reference/tier1/`: Deterministic exact scores for `E0` and held-out algebraic identities.
- `reference/tier2/`: Blind commit-before-reveal reference outputs for `E1`, `E2`, and `E3`.
- `SHA256SUMS`: Integrity manifest verified with `shasum -a 256 -c SHA256SUMS`.
