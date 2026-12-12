# Growth-Rate Reporting Checklist

Complete every applicable row in Stage 5 using `✅` (passed with evidence), `🟡` (partial or justified caveat), or `❌` (not met) and record the table in `growth-rate-analysis-log.md`.

| Item                                                                                                     | Status | Location                      | Note                   |
|:-------------------------------------------------------------------------------------------------------- |:------ |:----------------------------- |:---------------------- |
| Exact date index (infection, onset, specimen, hospitalisation, or report) and time step stated           | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 1    |
| Right-truncation window documented with completeness `F_t`, nowcast draws, or justified cutoff           | 🟡      | `growth-rate-analysis-log.md` | Complete in Stages 1–2 |
| Day-of-week reporting cycles, testing changes, and missing dates audited                                 | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 1    |
| Latent smoother, smoothness prior, and observation likelihood (NB2 default) specified                    | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 2    |
| Fixture `SHA256SUMS` verified and Tier 1 plus selected Tier 2 fixtures (`G1`–`G3`) passed blindly        | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 3    |
| Convergence, posterior predictive count checks, and lag-1/lag-7 residual checks reported                 | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 4    |
| Right-edge sensitivity to smoothing priors and completeness perturbations audited                        | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 4    |
| Growth rate `r(t)` reported in explicit log units with 50% and 95% intervals and `P(r(t) > 0)`           | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 5    |
| Doubling or halving time reported only where the 95% interval for `r(t)` excludes zero                   | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 5    |
| Exact 1-indexed discrete Wallinga and Lipsitch conversion used with documented GI source and uncertainty | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 5    |
| Turning points challenging quasi-exponential conversion flagged with `rt-estimation` handoff noted       | 🟡      | `growth-rate-analysis-log.md` | Complete in Stage 5    |
