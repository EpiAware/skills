# Stage 1: Scope, Ascertainment Pyramid, and Data Audit

Define the target severity estimand and audit the surveillance data before choosing any model.
Record every decision under `## Stage 1` in `severity-analysis-log.md`.

## Steps

1. **Define the severity estimand and denominator**.
   Separate symptomatic case fatality ratio (CFR), hospitalised fatality ratio (HFR), and infection fatality ratio (IFR) explicitly along the surveillance ascertainment pyramid following [Garske et al. (2009)](https://doi.org/10.1136/bmj.b2840).
   Never equate reported CFR with true IFR unless serosurvey or ascertainment adjustments are explicitly modelled.
2. **Audit data structure and censoring regime**.
   Classify the input as either aggregate daily or weekly case and death counts, a primary-ascertained linelist with competing outcomes (`death`, `recovered`, `censored`), or stratified counts by age or risk group.
   Check whether the epidemic is actively growing, peaking, or declining, and record the observation cutoff date `T`.
   Verify that right-censored patients remain in primary-ascertained linelists and are never silently dropped.
3. **Audit delay sources and competing outcomes**.
   On linelist data, check whether onset-to-death and onset-to-recovery dates are recorded, whether both are interval-censored, and whether time-to-death is shorter than time-to-recovery per [Ghani et al. (2005)](https://doi.org/10.1093/aje/kwi230).
   On aggregate series, record the external onset-to-death delay source (preferring a Stage 5 `delay-handoff.json` and `delay-posterior-draws.csv` from `delay-distribution`).
4. **Audit stratification, sparsity, and temporal shifts**.
   Check death counts per stratum for sparse or zero-death cells (such as young age groups) and inspect whether variants, treatments, or testing policy shifted during the study window.
   Load [references/severity-pitfalls.md](severity-pitfalls.md) now to review bias signatures before specification.

## Exit Gate

Append `## Stage 1` to `severity-analysis-log.md` containing the declared estimand (`CFR`, `HFR`, or `IFR`), denominator and ascertainment caveats, data structure, cutoff `T`, delay source, stratification plan, and detected data issues.
Proceed to Stage 2 only after `## Stage 1` is written.
