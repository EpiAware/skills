# Stage 1: Scope, Data Audit, and Bias Classification

Define the epidemiological estimand and audit the linelist before choosing a distribution or writing model code.
Load [bias-decision-tree.md](bias-decision-tree.md) to classify censoring, truncation, and dynamical bias.

Confirm the target delay (incubation period, onset-to-hospitalisation, onset-to-death, or onset-to-report) and the user's preferred language or toolchain first.
Route raw uncleaned surveillance extracts to `linelist-data-audit` before fitting.
Route infector-infectee pairs, multi-infector clusters, or generation-interval deconvolution to `transmission-pairs`.

## Steps

1. **Define the estimand and support**.
   State exact primary and secondary events, measurement units in days or hours, whether the target is the forward delay distribution, and whether negative delays are biologically possible.
2. **Audit the linelist across six dimensions**.
   - Sample size $N$ and stratum counts.
     Flag small sample sizes ($N \lesssim 50$) for prior-sensitivity risk.
   - Primary and secondary window widths $w_P = P_U - P_L$ and $w_S = S_U - S_L$, including single-day dates, unequal widths, overlapping windows ($S_L < P_U$), and disjoint exposure windows.
   - Missing dates, zero differences ($S_L = P_L$), negative differences ($S_L < P_L$), and exact duplicates.
     Confirm biological impossibility with the user before dropping any zero or negative delay.
   - Ascertainment direction: primary-ascertained prospective cohorts followed to cutoff $T$ induce right censoring, whereas secondary-ascertained retrospective surveillance up to cutoff $T$ induces right truncation.
   - Data closure date $T$ relative to the delay upper tail.
     Decide whether truncation applies from data closure relative to the longest plausible delay, never from the calendar date of analysis.
   - Epidemic phase, growth rate $r$ during observation, and stratifying covariates such as exposure route, variant, age, or hospital.
3. **Classify bias adjustments**.
   Follow [bias-decision-tree.md](bias-decision-tree.md) to select double interval censoring, right censoring or right truncation, and optional tilted primary weighting.
   Stop and clarify with the user if ascertainment direction, closure cutoff $T$, or event ordering is ambiguous.
4. **Record unmodelled field biases**.
   Note susceptible depletion, coprimary or tertiary transmission pairs, *missing-not-at-random* (MNAR) reporting, and competing risks for transparent Stage 5 reporting.

Log `## Stage 1` in `delay-analysis-log.md` with the estimand, six-part audit summary, bias classification, and user stack, then open [02-specification-and-scaling.md](02-specification-and-scaling.md).
