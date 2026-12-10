# Linelist Data Audit Canonical Fixtures

These static CSV and JSON files provide deterministic, language-neutral verification for pre-modelling linelist auditing and cleaning pipelines with zero Julia or Python runtime dependency for skill users.

## File Layout

- `data/manifest.json`: observable file metadata, date conventions, and fixture triggers (zero ground truth).
- `data/L1_date_swaps_and_amendments.csv`: mandatory baseline with exact duplicates, amended vintages, biologically impossible date orders, and active unresolved cases.
- `data/L2_heaping_and_mixed_precision.csv`: weekly date heaping, mixed date and timezone-offset timestamp precision, and unique quasi-identifier cells for anonymity checks.
- `data/L3_informative_missingness.csv`: informative missing exposure dates correlated with reporting delay and severity alongside right-truncated recent cases near cutoff.
- `reference/tier1/tier1_checks.json`: off-truth toy checks for deduplication, timezone normalisation, weekday chi-squared heaping, and $k$-anonymity counting.
- `reference/tier2/*.json`: held-out audit-flag expectations, cleaning-ledger totals, bias metrics, and negative-control failure signatures (inspect only after blind commit).
- `SHA256SUMS`: SHA-256 checksums for all fixture files (`shasum -a 256 -c SHA256SUMS`).

## Verification Rules

1. Verify file integrity with `shasum -a 256 -c SHA256SUMS` before running any audit code.
2. Run Tier 1 checks from `reference/tier1/tier1_checks.json` first on synthetic toy inputs.
3. Run your unmodified audit and cleaning script blindly on all triggered CSVs in `data/` and commit your script, rules, and cleaning ledgers to `data-audit-log.md` and git before opening `reference/tier2/`.
4. Verify exact ledger conservation (every raw row accounted for), accurate defect counts, UTC timezone normalisation, and separation of missing dates from right-truncated cases.
