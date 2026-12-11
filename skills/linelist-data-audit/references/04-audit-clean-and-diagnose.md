# Stage 4: Real-Data Audit, Cleaning Ledger, and Privacy Diagnostics

Requires `## Stage 3` logged in `data-audit-log.md` with a passing commit SHA.

## Steps

1. **Run the verified audit pipeline on the real dataset**.
   Keep the raw input file strictly read-only and write all audited outputs to a separate cleaned directory.
   Record exact row counts in a deterministic cleaning ledger (`raw_rows`, `exact_duplicates_removed`, `vintage_amendments_superseded`, `flagged_date_errors`, `clean_retained`, `excluded_with_reason`).
   Verify that the ledger sums exactly to `raw_rows` with zero silently dropped records, stopping to fix the pipeline if conservation fails.
2. **Classify every missing or anomalous date cleanly**.
   Keep erroneous or swapped dates, genuinely unrecorded missing dates, and right-truncated events near cutoff in distinct flag categories ([chronodist](https://github.com/seabbs/chronodist)).
   Never repair swapped dates silently unless confirmed against an authoritative upstream vintage or clinical record.
3. **Diagnose informative missingness and heaping**.
   Compare delay distributions, reporting lags, and clinical severity between rows with observed versus missing dates to test missing completely at random (MCAR) or missing at random (MAR) against missing not at random (MNAR).
   Report complete-case bias explicitly whenever missingness correlates with delay length or severity, and block silent complete-case filtering.
   Inspect weekday frequencies, digit preference, and timezone-offset shifts across every surveillance stream.
4. **Audit de-identification and $k$-anonymity before sharing**.
   Remove direct identifiers (`name`, `nhs_number`, exact address, free-text notes) and check quasi-identifier equivalence classes (for example `age_group` x `region` x `onset_date`).
   Flag any equivalence class below the declared $k$-anonymity threshold (commonly $k < 2$ or $k < 5$), document coarsening or suppression rules, and never export a public linelist while identifiers or violations remain.
5. **Audit real-data scaling**.
   Confirm deduplication and rule checks stay clean at real $(N, S)$ without sparse-stratum silent drops.

Log `## Stage 4` in `data-audit-log.md`: cleaning ledger, missingness and heaping diagnostics, and privacy audit results before opening [05-report-and-handoff.md](05-report-and-handoff.md).
