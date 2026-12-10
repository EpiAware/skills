# Stage 4 Scoring, Calibration, and Diagnostics

Execute the locked evaluation plan on the real forecast dataset after Stage 3 verification passes cleanly.

## Multi-Scale Joint and Marginal Scoring

Compute the locked scores (`es` and `vs` for joint trajectories; `crps` and `wis` for marginals) on both `natural` and `log1p` scales.
Verify whether model rankings agree or reverse across scales and across joint versus marginal rules, and interpret disagreements using the Stage 2 visual audit.

## Calibration and Bias Diagnostics

For every model and horizon group, compute:

- Empirical `50%` and `90%` central interval coverage
- Czado non-randomised PIT histogram (`10` bins) to separate underdispersion (U-shape), overdispersion (hump), and location bias (skew)
- Funk et al. (2019) bias `B` in `[-1, 1]` to quantify systematic over-prediction (`B > 0`) or under-prediction (`B < 0`)

## Collective Relative Scores and Origin-Block Bootstrap

Compute collective relative scores ("average first, then normalise") strictly over matched targets where both candidate and baseline forecasts exist.
Report `baseline` self-ratio `1.0` as a sanity check and compute paired per-target score differences averaged within each origin before running the circular origin-block bootstrap for uncertainty intervals.
Never report averages of pointwise score ratios as collective model skill (Pohle et al. 2026).

## Vintage Sensitivity and Scaling Check

Re-run the headline comparison against `y_as_of_origin` alongside `y_matured` to test whether conclusions depend on revision maturity.
Verify empirically that the pipeline handles the observed origins `O`, horizons `H`, locations `L`, and ensemble size `K` without silent target drops or mismatched dimensions.

## Stage 4 Exit Gate

Append a `## Stage 4: Scoring, Calibration, and Diagnostics` entry to `evaluation-analysis-log.md` with tables, bootstrap CIs, calibration diagnostics, and vintage sensitivity findings before opening Stage 5.
