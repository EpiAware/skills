# Stage 5: Reporting and Downstream Handoff

Requires `## Stage 4` logged in `transmission-pairs-analysis-log.md`. Complete the auditable checklist, report uncertainty honestly, and export downstream generation-interval artefacts matching the `rt-estimation` contract using [charniga-table3-checklist.md](charniga-table3-checklist.md) and [gi-handoff-contract.md](gi-handoff-contract.md).

## 1. Required Numerical Summaries

Report both latent parameters (with explicit parameterisation such as Gamma shape and scale plus rate) and interpretable summaries with uncertainty intervals:
- Mean, standard deviation, and quantiles `0.025, 0.05, 0.25, 0.50, 0.75, 0.95, 0.975, 0.99`.

- Presymptomatic transmission fraction (`P(GI < IP_1)` when modelled jointly, or `P(SI < 0)` for serial-interval models) with uncertainty bounds.

- Both full-cluster mixture estimates and high-confidence-pair sensitivity estimates when ambiguous infectors are present.

- Explicit statement of whether the reported `GI` is intrinsic, forward realised, backward realised, or an `SI` proxy with variance caveat.

## 2. Honest Checklist Completion

Fill every item in [charniga-table3-checklist.md](charniga-table3-checklist.md) (`Item | Status | Location | Note`) with `✅` (passed), `🟡` (partial or justified caveat), or `❌` (unmet or skipped). Never mark a check `✅` without pointing to its concrete evidence in `transmission-pairs-analysis-log.md` or exported files.

## 3. Downstream Handoff Export

Export `gi-handoff.json` and `gi-posterior-draws.csv` following [gi-handoff-contract.md](gi-handoff-contract.md) so `rt-estimation` and `growth-rate-estimation` consume a verified 1-indexed `gi_pmf_lag1` (`g_0 = 0`, summing to `1.0`) and parameter uncertainty draws cleanly. State limitations explicitly, including residual direction uncertainty, unmeasured coprimary or tertiary routes, and sensitivity to incubation-infectiousness correlation.

Log `## Stage 5` in `transmission-pairs-analysis-log.md`: completed checklist, exported handoff file paths, and key limitations.
