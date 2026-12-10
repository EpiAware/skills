# Stage 5: Checklist Reporting, Privacy Sign-Off, and Handoff

## Entry Gate

Verify that `data-audit-log.md` contains passing Stage 1 through Stage 4 records and a reconciled cleaning ledger.
Read [audit-checklist.md](audit-checklist.md) and [handoff-contracts.md](handoff-contracts.md) now.

## Steps

1. **Complete the 12-item audit checklist honestly**.
   Copy the table from [audit-checklist.md](audit-checklist.md) into the final report or `data-audit-log.md`.
   Mark each item `🟢` (verified with file or figure evidence), `🟡` (partial or caveat), or `🔴` (unverified or violated) with exact locations.
   Never upgrade a `🟡` or `🔴` item to `🟢` without reproducible evidence.
2. **Summarise data provenance, cleaning ledger, and limitations**.
   Report the exact raw-to-cleaned row ledger, every flagged defect category, heaping severity, timezone conversions, and missingness mechanism diagnostics.
   Document stream heterogeneity, unresolved date anomalies, and any bias that downstream models must accommodate rather than ignore.
3. **Complete data-sharing and anonymisation checks**.
   Follow [Charniga et al. (2024)](https://doi.org/10.1371/journal.pcbi.1012520) Table 3 guidance when preparing linelists for release: document censoring windows introduced by date coarsening, verify direct-identifier removal, and report $k$-anonymity compliance.
   Keep internal full-resolution analytical files distinct from coarsened public-release extracts.
4. **Export clean artefacts for downstream modelling skills**.
   Write the cleaned linelist CSV, machine-readable `cleaning_ledger.json`, and `provenance.json` following [handoff-contracts.md](handoff-contracts.md).
   Hand off directly to `delay-distribution`, `nowcasting`, or `rt-estimation` without re-filtering flagged rows silently.

## Exit Gate

Append `## Stage 5` to `data-audit-log.md` with the completed 12-item checklist, privacy sign-off, and exact paths to exported clean artefacts.
