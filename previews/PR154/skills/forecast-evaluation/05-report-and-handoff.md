# Stage 5: Reporting and Downstream Handoff

Prerequisite: `## Stage 1` to `## Stage 4` completed in `evaluation-analysis-log.md`. Load [evaluation-checklist.md](evaluation-checklist.md) and complete every row honestly.

## Steps
1. Complete the four-column table (`Item | Status | Location | Note`) in [evaluation-checklist.md](evaluation-checklist.md) using `✅`, `🟡`, or `❌`, erring on `🟡` whenever any caveat applies.

2. Present results in a consistent order. Start with visual criticism figures on natural and `log1p` scales against as-of-origin and matured truth. Follow with joint trajectory scores (`es`, `vs`, cumulative `crps`) and marginal scores (`crps` or `WIS` with decomposition). Finish with collective relative scores (baseline and matched `n`), block-bootstrapped paired differences, and calibration diagnostics (coverage, Funk bias, and Czado non-randomised PIT).

3. Document residual limitations explicitly:
    - `truth_delay` maturity lag and any pending recent origins excluded from scoring.

    - Sensitivity to baseline model choice and missing submissions.

    - Whether compared hub models had uncoupled draws across locations or unequal draw counts `m`.

    - Origin-to-origin variability where score gaps are small.

4. Record actionable handoff notes for upstream skills:
    - Turning-point lag, horizon miscalibration, or uncoupled trajectories -&gt; loop back to `epidemic-forecasting`, `rt-estimation`, or `growth-rate-estimation` (forward damping, delay convolution, smoothing, or dispersion specification).

    - Systematic underprediction or overconfidence on recent negative horizons -&gt; loop back to `nowcasting` (right-truncated delay drift, dispersion, or report-date effects).

Log `## Stage 5` in `evaluation-analysis-log.md` with the completed checklist, limitations, and upstream handoff notes.
