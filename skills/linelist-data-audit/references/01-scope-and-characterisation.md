# Stage 1: Scope and Data Characterisation

## Entry Gate

Create `data-audit-log.md` in the user's workspace before inspecting or modifying any raw data.
Read [data-defects-and-pitfalls.md](data-defects-and-pitfalls.md) and [audit-checklist.md](audit-checklist.md) alongside this stage.

## Steps

1. **Complete the six-part data characterisation checklist**.
   Follow the six data-source characteristics in [Abbott et al. (2026)](https://github.com/seabbs/a-workflow-for-infectious-disease-modelling).
   Record each characteristic in `data-audit-log.md` before writing cleaning code:
   - **Metadata**: data custodian, extraction date, vintage cutoff timestamp, and upstream surveillance source.
   - **Scope**: geographic area, population covered, case definitions, and inclusion or exclusion criteria.
   - **Resolution**: date versus timestamp precision, time zones, exposure windows, and geographic granularity.
   - **Data quality**: per-column missing rates, sentinel encodings (`""`, `NA`, `9999`), reporting delays, ascertainment shifts, pillar mixing, and weekend or holiday artefacts.
   - **Data utility**: epidemiological estimands informed directly or indirectly and suitability for the downstream modelling task.
   - **Practical considerations**: governance, privacy or anonymisation constraints, update cadence, and the deterministic cleaning-ledger schema (`raw_rows`, `kept`, `flagged`, `corrected`, `excluded`).
2. **Audit surveillance stream homogeneity and schema stability**.
   Check whether multiple surveillance streams (for example hospital sentinel and community laboratory feeds) are mixed in one extract ([Sherratt et al. 2021](https://doi.org/10.1098/rstb.2020.0283)).
   Record any case-definition changes, denominator shifts, or backfill revision policies ([Badker et al. 2021](https://doi.org/10.1136/bmjgh-2021-005542)).
3. **Inspect date columns, identifiers, and privacy risk**.
   List every date or timestamp column, biological ordering constraint, and primary or vintage identifier.
   Note censoring windows, signed versus positive delay expectations, and quasi-identifiers (`age_group`, `region`, exact event dates) that affect public sharing ([Charniga et al. 2024](https://doi.org/10.1371/journal.pcbi.1012520)).
4. **Confirm downstream modelling targets**.
   Ask the user which downstream task (`delay-distribution`, `nowcasting`, `rt-estimation`, or archival sharing) will consume the audited extract.

## Exit Gate

Append `## Stage 1` to `data-audit-log.md` with the six-part characterisation, stream and schema audit, date-ordering map, and downstream consumer.
Proceed to [02-defect-rules-and-ledger.md](02-defect-rules-and-ledger.md).
