# Stage 5 Reporting and Downstream Handoff

Summarise verified evaluation findings honestly and hand diagnostic evidence back to upstream modelling workflows when systematic failures appear.

## Auditable Checklist

Read [evaluation-checklist.md](evaluation-checklist.md) and complete every row using explicit status markers (`✅` passed and verified, `🟡` partial or conditional with stated caveat, `❌` failed or omitted).
Every `✅` entry must point to concrete logged evidence in `evaluation-analysis-log.md`.

## Reproducible Summary Tables and Limitations

Report headline results on both natural and `log1p` scales, including:

- Joint (`es`, `vs`) and marginal (`crps`, `wis`) scores alongside collective relative scores and origin-block bootstrap CIs
- Calibration metrics (`50%` and `90%` coverage, Czado PIT shape, and Funk bias)
- Matched-target counts and any omitted targets or models
- Explicit limitations covering observation vintage maturity, effective origin count, phase stratification caveats, and scale sensitivity

## Downstream and Upstream Handoff

Forecast evaluation often uncovers upstream model misspecification rather than pure scoring differences.
When diagnostics identify specific failure modes, export structured feedback for the relevant upstream skill:

- Persistent horizon-dependent phase lag, missing trajectory autocorrelation, or miscalibrated growth uncertainty: hand back to `rt-estimation` with origin-level `es`, `vs`, PIT, and natural-vs-`log1p` plots.
- Systematic distortion on recent horizons, under-predicted `y_matured` counts, or vintage-dependent ranking collapse: hand back to `nowcasting` with `y_as_of_origin` versus `y_matured` comparisons and horizon-by-horizon bias metrics.

## Stage 5 Exit Gate

Append `## Stage 5: Reporting and Downstream Handoff` to `evaluation-analysis-log.md` containing the completed checklist table, limitations, and exported handoff notes.
