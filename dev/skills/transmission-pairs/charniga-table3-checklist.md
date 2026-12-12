# Charniga et al. (2024) Table 3 Transmission-Pair Checklist

Complete every row in Stage 5 using `✅` (passed with evidence), `🟡` (partial or justified caveat), or `❌` (not met). Grounded in [Charniga et al. (2024)](https://doi.org/10.1371/journal.pcbi.1012520) Table 3.

| Item                                                                                        | Status | Location                             | Note                       |
|:------------------------------------------------------------------------------------------- |:------ |:------------------------------------ |:-------------------------- |
| Target estimand distinguished (intrinsic GI, realised GI, or SI)                            | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stage 1        |
| Primary and secondary censoring windows audited and modelled with double interval censoring | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stages 1–2     |
| Negative serial intervals retained without clamping or onset re-ordering                    | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stages 1–2     |
| Transmission direction basis documented and uncertain pairs flagged                         | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stage 1        |
| Ambiguous or multiple candidate infectors handled via mixture or sensitivity                | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stages 2 and 4 |
| High-confidence-pair sensitivity comparison reported alongside full fit                     | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stage 4        |
| Epidemic growth and right-truncation cutoff `T` addressed or justified                      | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stages 1–2     |
| GI derived via `SI = GI + IP_2 - IP_1` with variance propagation when applicable            | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stages 2 and 4 |
| Canonical Tier 1 and blind commit-before-reveal Tier 2 checks passed                        | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stage 3        |
| Observed-scale PPCs, presymptomatic fraction, and 1-indexed GI handoff exported             | 🟡      | `transmission-pairs-analysis-log.md` | Complete in Stages 4–5     |
