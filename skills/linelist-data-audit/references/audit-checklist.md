# Auditable 12-Item Linelist Data-Audit Checklist

Mark each item `🟢` (verified with file or figure evidence), `🟡` (partial or documented caveat), or `🔴` (unverified or violated).
Never mark an item `🟢` without pointing to the exact script, ledger, or figure in `Location`.

| # | Item | Status | Location | Note |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Six-part data characterisation logged (`origin`, `scope`, `resolution`, `missingness`, `biases`, `ledger`) | 🟡 | | |
| 2 | Surveillance stream homogeneity and case-definition shifts audited | 🟡 | | |
| 3 | Raw input kept read-only with deterministic cleaning script and exact ledger conservation | 🟡 | | |
| 4 | Exact duplicate rows separated from amended vintage updates (latest vintage retained) | 🟡 | | |
| 5 | Biologically impossible date orderings flagged rather than silently dropped | 🟡 | | |
| 6 | Biologically plausible negative delays (e.g. presymptomatic serial intervals) preserved | 🟡 | | |
| 7 | Mixed date and timezone-offset timestamps normalised to UTC before date arithmetic | 🟡 | | |
| 8 | Weekly and digit-preference date heaping tested and documented | 🟡 | | |
| 9 | Erroneous dates, unrecorded missing dates, and right-truncated events classified separately | 🟡 | | |
| 10 | Missingness mechanism tested against delay length and severity (no silent complete-case drop) | 🟡 | | |
| 11 | Stage 3 canonical fixtures (`L1`–`L3`) verified with blind commit before Tier 2 reveal | 🟡 | | |
| 12 | Direct identifiers removed and $k$-anonymity checked before external sharing | 🟡 | | |
