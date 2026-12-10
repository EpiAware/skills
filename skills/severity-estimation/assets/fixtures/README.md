# Canonical Severity-Estimation Fixtures (`S1`–`S3`)

These static UTF-8 CSV and JSON files verify core CFR, HFR, and IFR estimation logic in any language without requiring Julia or Python at user runtime.
Verify integrity before Stage 3 with `shasum -a 256 -c SHA256SUMS`.

## Directory Contract

- `data/` holds observable inputs and `manifest.json` (zero ground truth).
- `reference/tier1/` holds deterministic convolution and off-truth log-likelihood checks at `theta_a`, `theta_b`, and `theta_c`.
- `reference/tier2/` holds reference MLEs, intervals, nonparametric benchmarks, and negative-control failure signatures (inspect only after committing blind Stage 3 fits).

## Fixture Summary

| ID | Trigger | Observable CSV Schema | Primary Failure Modes Caught |
| :--- | :--- | :--- | :--- |
| `S1_growing_outbreak_aggregate` | Mandatory aggregate baseline | `day,cases,deaths` (`T = 45`, `onset_to_death_pmf_lag0` in `manifest.json`) | Naive cumulative `D(T)/C(T)` downward bias during epidemic growth |
| `S2_competing_risks_linelist` | Primary-ascertained competing-risks linelist | `id,onset_day,outcome,outcome_day,obs_cutoff` (`N = 1000`, `obs_cutoff = 28`) | Upward bias in `D/(D+R)` when death is faster than recovery; downward bias in `D/N` |
| `S3_age_stratified_sparse` | Age- or risk-stratified severity | `day,age_group,cases,deaths` (`T = 40`, 4 strata `0-19`, `20-49`, `50-69`, `70+`) | Pooled age blindness, sparse-stratum instability, and unadjusted `70+` growth bias |
