# Stage 01: Scope and Transmission-Pair Data Audit

Define the target estimand and audit the pair or cluster records before choosing a likelihood or fitting any model.
Record every audit finding in `transmission-pairs-analysis-log.md` before loading Stage 02.

## 1. Define the Target Estimand

Distinguish the exact quantity required by the user and downstream models.

- **Intrinsic generation interval (`GI`)**: time from infection of an infector to infection of an infectee in a fully susceptible population.
- **Forward versus backward realised `GI`**: realised intervals observed during epidemic growth or contraction differ from the intrinsic `GI`, with backward pairs underestimating the intrinsic mean during growth ([Champredon & Dushoff 2015](https://doi.org/10.1098/rspb.2015.2026); [Britton & Scalia Tomba 2019](https://doi.org/10.1098/rsif.2018.0670)).
- **Serial interval (`SI`)**: time from symptom onset of the infector to symptom onset of the infectee, related to `GI` and incubation periods by `SI = GI + IP_2 - IP_1`.
- **Presymptomatic transmission fraction**: `P(GI < IP_1)` (or observable proxy `P(SI < 0)` when presymptomatic spread produces negative serial intervals).

## 2. Audit Pair Structure and Bias Regimes

Load [pair-methodology.md](pair-methodology.md) if any bias regime below is ambiguous.

- **Interval censoring**: verify primary and secondary date windows `(p_lower, p_upper, s_lower, s_upper)` and note daily or multi-day exposure widths.
- **Negative serial intervals**: count pairs with `s_lower < p_lower` and never discard, clamp, or re-order them by onset date when presymptomatic transmission is possible ([Charniga et al. 2024](https://doi.org/10.1371/journal.pcbi.1012520) Table 3).
- **Direction uncertainty**: record how transmission direction was established (epidemiological exposure history, travel, or genomic linkage) and flag pairs whose direction is uncertain.
- **Candidate infector multiplicity**: count single-infector pairs versus ambiguous clusters with multiple candidate infectors, coprimary exposures, or possible missing intermediate (tertiary) links.
- **Observation cutoff and growth**: record the final observation date `T` and whether incidence was growing, flat, or declining during pair ascertainment.
- **Linked incubation data**: check whether an incubation-period cohort is available alongside `SI` pairs to deconvolve `GI`.

## 3. Stage 01 Exit Gate

Append the estimand, ascertainment regime, negative-pair count, direction certainty, cluster multiplicity, cutoff `T`, and Charniga Table 3 audit items to `transmission-pairs-analysis-log.md`.
Confirm any unresolved data ambiguity with the user before opening Stage 02.
