# [Linelist Data Audit](@id skill-linelist-data-audit)

The `linelist-data-audit` skill guides method- and tool-neutral pre-modelling auditing and cleaning of epidemiological linelists and surveillance extracts.
It sits upstream of `delay-distribution`, `nowcasting`, and `rt-estimation` to catch structural data defects before statistical modelling begins.

## Methodological Grounding

The workflow pairs the six-part data characterisation checklist from Abbott et al. (2026) with surveillance data-defect audits (Badker et al. 2021; Sherratt et al. 2021), the `chronodist` three-way missingness taxonomy, and Charniga et al. (2024) anonymisation rules.

- **Stage 1 (Scope and data characterisation)** logs provenance, scope, resolution, missingness inventory, reporting biases, stream homogeneity, and the initial cleaning-ledger schema.
- **Stage 2 (Defect rules, scaling, and ledger design)** specifies exact-duplicate versus vintage-amendment precedence, impossible biological date orders, UTC timezone normalisation, heaping checks, and missing-versus-truncated separation.
- **Stage 3 (Canonical verification)** tests off-truth Tier 1 rules and runs blind audit verification on synthetic dirty-data fixtures `L1`–`L3` before revealing Tier 2 expectations.
- **Stage 4 (Real-data audit and diagnostics)** builds an exact row-conserving cleaning ledger, tests informative missingness against delay length and severity, and checks de-identification and $k$-anonymity.
- **Stage 5 (Reporting and handoff)** completes the 12-item audit checklist, records privacy sign-off, and exports the cleaned linelist, `cleaning_ledger.json`, and `provenance.json`.

## Key Pitfalls Guarded

- Dropping all rows with duplicated `case_id` values or retaining an older preliminary vintage over a later amendment.
- Silently deleting biologically impossible date orders (`onset > death`, `hospital > death`, `onset > report`) without logging them in a deterministic cleaning ledger.
- Slicing mixed timezone-offset timestamps as raw 10-character prefixes without UTC normalisation, creating spurious negative delays.
- Lumping genuinely unrecorded missing dates with right-truncated recent cases near cutoff, or silently applying complete-case filtering under MNAR missingness.
- Sharing linelists externally with $k = 1$ unique quasi-identifier combinations.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for downstream modelling or cross-checks, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
