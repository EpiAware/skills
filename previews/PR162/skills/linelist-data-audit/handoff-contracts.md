# Clean-Data and Cleaning-Ledger Handoff Contracts

Downstream skills consume audited linelists without repeating silent row-filtering or losing provenance.

## Required Export Artefacts
1. **Audited linelist CSV** (`outputs/audited_linelist.csv`):
    - One row per deduplicated `case_id` (latest valid `vintage_date` retained).

    - Dates normalised to UTC ISO 8601 (`YYYY-MM-DD`) alongside explicit window bounds (`primary_lower`, `primary_upper`, `secondary_lower`, `secondary_upper`) when coarsened.

    - Explicit audit flag columns (`audit_flag`, `missingness_class`, `stream`, `cutoff_date`) keeping `erroneous_date`, `missing_unrecorded`, and `right_truncated` distinct.

2. **Deterministic cleaning ledger** (`outputs/cleaning_ledger.json`):
    - Exact integer counts: `raw_rows`, `exact_duplicates_removed`, `vintage_amendments_superseded`, `flagged_date_errors`, `clean_retained`, `excluded_with_reason`, and `ledger_total_accounted == raw_rows`.

    - Per-rule justification strings for any correction or exclusion.

3. **Provenance and privacy metadata** (`outputs/provenance.json`):
    - Extraction timestamp, vintage cutoff date, timezone rule, surveillance streams present, heaping diagnostic summary, missingness-bias check, and $k$-anonymity status (if shared externally).

## Downstream Skill Consumers
- **`delay-distribution`**: consume UTC-normalised event windows, `cutoff_date`, and `missingness_class`. Retain `right_truncated` and primary-ascertained censored rows without silent complete-case filtering, and never treat `flagged_date_errors` as valid delays.

- **`nowcasting`**: aggregate deduplicated latest-vintage cases (or archive per-vintage extracts cleanly) into `(reference_date, report_date, delay, count)` triangles while preserving `stream` stratification and reporting-date calendar metadata.

- **`rt-estimation`**: build incidence series from deduplicated, stream-audited extracts and propagate documented ascertainment or case-definition breakpoints into Stage 1.
