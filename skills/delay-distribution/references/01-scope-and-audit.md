---
stage: 01-scope-and-audit
requires: none
produces: delay-analysis-log.md#stage-01
next: references/02-specification-and-scaling.md
---

# Stage 01: Scope, Data Audit, and Bias Classification

Define the epidemiological estimand and audit the linelist before choosing a distribution or writing model code.
Read [bias-decision-tree.md](bias-decision-tree.md) when classifying censoring, truncation, or dynamical bias.

## Entry Gate

- Confirm the user's scientific question, target delay (incubation period, onset-to-hospitalisation, onset-to-death, or onset-to-report), and preferred language or toolchain.
  Route raw uncleaned surveillance extracts to `linelist-data-audit` first, and route infector-infectee pairs, multi-infector clusters, or generation-interval deconvolution to `transmission-pairs`.
  Do not suggest tools unless asked, and load `epiaware-packages` only if the user opts into EpiAware Julia packages.

## Steps

1. **Define the estimand and support**.
   State exact primary and secondary events, measurement units (days or hours), whether the target is the forward delay distribution, and whether negative delays are biologically possible (e.g. presymptomatic serial intervals per Charniga Table 3).
2. **Audit the linelist across six dimensions**.
   - Sample size $N$ and stratum counts (flag small $N \lesssim 50$ for prior-sensitivity risk).
   - Primary and secondary window widths $w_P = P_U - P_L$, $w_S = S_U - S_L$, including single-day dates ($w=1$ is still interval-censored), unequal widths, overlapping windows ($S_L < P_U$), and disjoint exposure windows.
   - Missing dates, zero differences ($S_L = P_L$), negative differences ($S_L < P_L$), and exact duplicates.
   - Ascertainment direction: primary-ascertained cohort (followed prospectively to cutoff $T$, inducing right censoring) versus secondary-ascertained surveillance (retrospective capture up to cutoff $T$, inducing right truncation).
   - Data closure date $T$ relative to the delay upper tail (decide whether truncation applies from when the data were closed relative to the longest plausible delay, never from the calendar date of analysis).
   - Epidemic phase and growth rate $r$ during observation, plus stratifying covariates (exposure route, variant, age, hospital); route multi-infector or transmission-pair ambiguity to `transmission-pairs`.
3. **Classify required bias adjustments using [bias-decision-tree.md](bias-decision-tree.md)**.
   - Always adjust for double interval censoring unless exact continuous timestamps are recorded.
   - Apply right censoring for primary-ascertained incomplete follow-up, or right truncation for secondary-ascertained ongoing surveillance.
   - Never apply both forward right truncation and backward $e^{-rx}$ dynamical adjustment together.
   - Flag wide primary windows ($w_P \ge 3$ days) under rapid growth ($|r| w_P \gtrsim 0.5$) for non-uniform primary weighting.
4. **Record unmodelled field biases** (susceptible depletion, coprimary or tertiary transmission pairs, MNAR reporting, competing risks) to report transparently in Stage 05.

## Stop Rules

- Stop and clarify with the user if ascertainment direction, date-closure cutoff $T$, or event ordering is ambiguous in the raw data.
- Never drop zero or negative delays silently without confirming biological impossibility with the user.

## Exit Gate

Append a `## Stage 01` section to `delay-analysis-log.md` containing the estimand, 6-part audit summary, bias classification, and user-chosen stack.
Then proceed to [02-specification-and-scaling.md](02-specification-and-scaling.md).
