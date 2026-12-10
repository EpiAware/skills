# Transmission-Pairs Canonical Fixtures

These static fixtures verify transmission-pair likelihoods, candidate-infector mixture models, and joint generation-interval deconvolution without prescribing a programming language or inference tool.
Every CSV under `data/` contains only observable pair or cohort fields and carries zero ground-truth parameters.

## Fixture Overview

| Fixture | Observable files | Trigger | Primary buggy modes caught |
| :--- | :--- | :--- | :--- |
| `P1_signed_dic_pairs` | `data/P1_signed_dic_pairs.csv` | Mandatory | Dropping negative serial intervals, reversing pairs by onset date, ignoring daily double interval censoring |
| `P2_ambiguous_multi_infector` | `data/P2_ambiguous_multi_infector.csv` | Ambiguous or multiple candidate infectors | Naive nearest-onset or earliest-onset assignment |
| `P3_joint_gi_from_si_and_ip` | `data/P3_incubation_cohort.csv`, `data/P3_serial_pairs.csv` | Deriving GI from SI plus incubation period | Substituting serial-interval variance for generation-interval variance |

## Column Schemas

- `P1_signed_dic_pairs.csv`: `pair_id`, `p_lower`, `p_upper`, `s_lower`, `s_upper`, `direction_confidence`, `obs_cutoff`.
- `P2_ambiguous_multi_infector.csv`: `infectee_id`, `cluster_id`, `candidate_id`, `p_lower`, `p_upper`, `s_lower`, `s_upper`, `prior_weight`, `is_high_confidence`.
- `P3_incubation_cohort.csv`: `case_id`, `p_lower`, `p_upper`, `s_lower`, `s_upper`.
- `P3_serial_pairs.csv`: `pair_id`, `p_lower`, `p_upper`, `s_lower`, `s_upper`.

## Verification Protocol

Verify checksums first with `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/`.
Use `reference/tier1/tier1_checks.json` for deterministic off-truth log-likelihood checks before fitting.
Commit blind Tier 2 estimates to `transmission-pairs-analysis-log.md` before opening any file under `reference/tier2/`.
