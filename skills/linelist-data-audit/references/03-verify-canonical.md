# Stage 3: Canonical Dirty-Data Verification

## Entry Gate

Verify that `data-audit-log.md` contains completed Stage 1 and Stage 2 entries with locked rules and fixture list.
Never open `assets/fixtures/reference/tier2/` before committing your blind fixture outputs.

## Steps

1. **Verify fixture checksum integrity**.
   Confirm `shasum -a 256 assets/fixtures/SHA256SUMS` matches the digest pinned in `SKILL.md`, and run `shasum -a 256 -c SHA256SUMS` inside `skills/linelist-data-audit/assets/fixtures/`.
   Stop immediately if any checksum fails.
2. **Pass Tier 1 off-truth rule checks**.
   Test your unmodified audit functions against `assets/fixtures/reference/tier1/tier1_checks.json`.
   Verify exact-duplicate versus vintage-amendment precedence, UTC midnight timezone normalisation, weekday chi-squared heaping arithmetic, and $k$-anonymity equivalence-class counting.
3. **Run blind verification on triggered fixtures (`L1`–`L3`)**.
   Execute your exact Stage 2 audit and cleaning script on every triggered CSV in `assets/fixtures/data/` without inspecting `reference/tier2/`.
   Verify exact cleaning-ledger conservation: every raw input row must be accounted for across exact duplicates removed, vintage rows superseded, flagged anomalies, and clean retained rows.
4. **Commit blind outputs before revealing Tier 2 references**.
   Append your blind audit-flag counts, cleaning ledgers, heaping statistics, $k$-anonymity counts, and missingness-bias diagnostics to `data-audit-log.md`.
   Commit your script and `data-audit-log.md` to git (or record an immutable timestamped snapshot if outside git) and record the commit SHA in `data-audit-log.md`.
5. **Compare against `reference/tier2/`**.
   Open only the triggered JSON files in `assets/fixtures/reference/tier2/`.
   Confirm exact agreement on deduplication counts, impossible-order counts, UTC versus naive negative-delay counts, $k$-anonymity unique cells, and informative-missingness bias direction and magnitude.
   If any check fails, fix the audit code, re-run blindly, and record the new commit SHA.

## Exit Gate

Append `## Stage 3` to `data-audit-log.md` with checksum status, Tier 1 results, blind commit SHA, and Tier 2 comparison summary.
Proceed to [04-audit-clean-and-diagnose.md](04-audit-clean-and-diagnose.md).
