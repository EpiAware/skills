---
stage: 5
requires: evaluation-analysis-log.md#stage-4
produces: evaluation-analysis-log.md#stage-5
next: []
---

# Stage 5: Reporting and Downstream Handoff

Summarise visual and quantitative findings transparently and feed diagnosed failure modes back into model development.
Read [references/evaluation-checklist.md](evaluation-checklist.md) and complete every row honestly.

## Entry Gate

Confirm Stages 1 to 4 are complete in `evaluation-analysis-log.md`.

## Steps

1. Complete the four-column table in [references/evaluation-checklist.md](evaluation-checklist.md) (`Item | Status | Location | Note`), using `✅`, `🟡`, or `❌` and erring on `🟡` whenever any caveat applies.
2. Present results in a consistent order.
   Start with visual criticism figures on natural and `log1p` scales against as-of-origin and matured truth.
   Follow with joint trajectory scores (`es`, `vs`, cumulative `crps`) and marginal scores (`crps` or `WIS` with decomposition).
   Finish with collective relative scores (noting baseline and matched `n`), block-bootstrapped paired differences, and calibration diagnostics (coverage, Funk bias, and Czado non-randomised PIT).
3. Document residual limitations explicitly:
   - `truth_delay` maturity lag and any pending recent origins excluded from scoring.
   - Sensitivity to the choice of baseline model and missing submissions.
   - Whether compared hub models had uncoupled draws across locations or unequal draw counts `m`.
   - Origin-to-origin variability where score gaps are small.
4. Record actionable handoff notes for upstream skills:
   - Turning-point lag, horizon miscalibration, or uncoupled trajectories -> loop back to `epidemic-forecasting`, `rt-estimation`, or `growth-rate-estimation` (forward damping, delay convolution, smoothing, or dispersion specification).
   - Systematic underprediction or overconfidence on recent negative horizons -> loop back to `nowcasting` (right-truncated delay drift, dispersion, or report-date effects).

## Exit Gate

Append the completed checklist, limitations, and upstream handoff notes to `evaluation-analysis-log.md`.
