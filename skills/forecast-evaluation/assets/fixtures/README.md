# Canonical Forecast Evaluation Fixtures (`E0`–`E4`)

These static CSV and JSON fixtures test evaluation and scoring pipelines without requiring Julia or Python at user runtime.
Verify integrity before Stage 3 with `shasum -a 256 -c SHA256SUMS`.

## Directory Contract

- `data/` holds observable inputs and metadata (`manifest.json`) only.
- `reference/tier1/` holds exact unit-kernel outputs for `E0` across three observation vectors (`y_a`, `y_b`, `y_c`).
- `reference/tier2/` holds reference scores, collective relative ratios, calibration metrics, propriety rankings, and negative-control signatures for `E1`–`E4`.
  Do not open `reference/tier2/` until blind outputs are committed to `evaluation-analysis-log.md`.

## Fixture Summary

| ID | Files in `data/` | Purpose |
|---|---|---|
| `E0` | `E0_unit_kernel.csv` | Deterministic `4 × 5` trajectory matrix scored at `y_a`, `y_b`, `y_c` to check exact `crps`, `es`, `vs(p = 0.5)`, `log1p`, cumulative `crps`, and 5-quantile `WIS` math (both EDF and fair conventions for `crps` and `es`). |
| `E1` | `E1_observations.csv`, `E1_forecasts.csv` | `20` tasks × `4` horizons × `M = 30` draws comparing `joint`, within-horizon-permuted `indep`, and `large_tuned` across low- and high-origin-count regimes on natural and `log(y + 1)` scales. |
| `E2` | `E2_observations.csv`, `E2_forecasts.csv` | `40` five-quantile targets comparing `baseline`, `model_better`, and `model_partial` (`n = 20`) to verify collective relative WIS (`arXiv:2612.07524`) and matched-target missingness handling. |
| `E3` | `E3_observations.csv`, `E3_vintages.csv`, `E3_forecasts.csv` | `64` count-sample cells (`M = 40`) comparing `calibrated`, `overconfident`, `unadjusted`, and `leaked` across `observed_as_of_origin`, `observed_matured`, and prospective vintage rules (`data_vintage_used <= origin_date`). |
| `E4` | `E4_observations.csv`, `E4_forecasts.csv` | `28` tasks × `3` correlated horizons × `M = 30` draws comparing `true_P` against `shifted`, `underdispersed`, `overdispersed`, `point_median`, and `corr_broken` to verify propriety of `crps`, `wis`, `es`, and `vs(p = 0.5)` and catch improper expected-draw MAE and raw `coverage_90` traps. |
