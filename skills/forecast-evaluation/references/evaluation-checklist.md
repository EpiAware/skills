# Forecast Evaluation Checklist

Record every item below in `evaluation-analysis-log.md` during Stage 5 using `✅` (verified with logged evidence), `🟡` (partial with explicit caveat), or `❌` (failed or omitted).

| Stage | Check Item | Status | Logged Evidence |
| :--- | :--- | :--- | :--- |
| Stage 1 | Target estimand, horizon grid, and forecast representation recorded | `✅ / 🟡 / ❌` | Stage 1 entry |
| Stage 1 | Observation vintages (`y_as_of_origin` and `y_matured`) audited | `✅ / 🟡 / ❌` | Stage 1 entry |
| Stage 1 | Pre-specified origin-available phase stratification (no ex-post extreme filtering, no model-dependent interim targets) | `✅ / 🟡 / ❌` | Stage 1 entry |
| Stage 2 | Mandatory visual criticism plots inspected (natural + `log1p`, fans + trajectories, dual vintages, multi-angle facets) | `✅ / 🟡 / ❌` | Stage 2 entry |
| Stage 2 | Scoring plan, convention (`EDF` vs `fair`), baseline, and matched-target rule locked prior to aggregate results | `✅ / 🟡 / ❌` | Stage 2 entry |
| Stage 2 | Algorithmic and statistical scaling checked across `O`, `H`, `L`, `M`, `K` | `✅ / 🟡 / ❌` | Stage 2 entry |
| Stage 3 | Fixture `SHA256SUMS` check and Tier 1 `E0` exact parity passed | `✅ / 🟡 / ❌` | Stage 3 entry |
| Stage 3 | Held-out property self-checks (`ES(d=1)=CRPS`, point-mass CRPS, `VS` shift, `WIS` normalisation, baseline self-ratio) passed | `✅ / 🟡 / ❌` | Stage 3 entry |
| Stage 3 | Blind commit-before-reveal Tier 2 verification (`E1`, `E2`, `E3`) passed | `✅ / 🟡 / ❌` | Stage 3 entry |
| Stage 4 | Joint (`es`, `vs`) and marginal (`crps`, `wis`) scores computed on natural and `log1p` scales | `✅ / 🟡 / ❌` | Stage 4 entry |
| Stage 4 | Calibration (`50%`/`90%` coverage, Czado PIT, Funk bias) diagnosed | `✅ / 🟡 / ❌` | Stage 4 entry |
| Stage 4 | Collective relative scores ("average first, then normalise") and paired origin-block bootstrap CIs reported | `✅ / 🟡 / ❌` | Stage 4 entry |
| Stage 4 | Vintage sensitivity checked across `y_as_of_origin` and `y_matured` | `✅ / 🟡 / ❌` | Stage 4 entry |
| Stage 5 | Limitations and upstream handoff artefacts (`rt-estimation` / `nowcasting`) documented | `✅ / 🟡 / ❌` | Stage 5 entry |
