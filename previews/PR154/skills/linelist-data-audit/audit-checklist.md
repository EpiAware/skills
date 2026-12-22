# Auditable 12-Item Linelist Data-Audit Checklist

Mark each item `✅` (verified with file or figure evidence), `🟡` (partial or documented caveat), or `❌` (unverified or violated). Never mark an item `✅` without pointing to the exact script, ledger, or figure in `Location`.

| Item                                                                                                                                  | Status | Location | Note |
|:------------------------------------------------------------------------------------------------------------------------------------- |:------:|:-------- |:---- |
| Six-part data characterisation logged (`Metadata`, `Scope`, `Resolution`, `Data quality`, `Data utility`, `Practical considerations`) |   🟡    |          |      |
| Surveillance stream homogeneity and case-definition shifts audited                                                                    |   🟡    |          |      |
| Raw input kept read-only with deterministic cleaning script and exact ledger conservation                                             |   🟡    |          |      |
| Exact duplicate rows separated from amended vintage updates (latest vintage retained)                                                 |   🟡    |          |      |
| Biologically impossible date orderings flagged rather than silently dropped                                                           |   🟡    |          |      |
| Biologically plausible negative delays (e.g. presymptomatic serial intervals) preserved                                               |   🟡    |          |      |
| Mixed date and timezone-offset timestamps normalised to UTC before date arithmetic                                                    |   🟡    |          |      |
| Weekly and digit-preference date heaping tested and documented                                                                        |   🟡    |          |      |
| Erroneous dates, unrecorded missing dates, and right-truncated events classified separately                                           |   🟡    |          |      |
| Missingness mechanism tested against delay length and severity (no silent complete-case drop)                                         |   🟡    |          |      |
| Stage 3 canonical fixtures (`L1`–`L3`) verified with blind commit before Tier 2 reveal                                                |   🟡    |          |      |
| Direct identifiers removed and $k$-anonymity checked before external sharing                                                          |   🟡    |          |      |
