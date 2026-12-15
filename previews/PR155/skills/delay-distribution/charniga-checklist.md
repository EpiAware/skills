# Charniga et al. (2024) Reporting Checklist

Auditable checklist adapted from Charniga et al. (2024, Tables 2 and 3, doi:10.1371/journal.pcbi.1012520, CC0 public domain). Mark each item `✅` (complete), `🟡` (partial or caveated), or `❌` (missing), and err on `🟡` when uncertain.

## Table 2: Estimation Items

| Item                                                                                                                                                              | Status | Location | Note |
|:----------------------------------------------------------------------------------------------------------------------------------------------------------------- |:------:|:-------- |:---- |
| Adjust for biases (double interval censoring always, plus right truncation or censoring when needed, reporting both truncation-adjusted and unadjusted estimates) |        |          |      |
| Fit and compare multiple probability distributions (at least two families plus visual fit)                                                                        |        |          |      |
| Correctly convert distribution parameters to summary statistics (explicit density and scale/rate check)                                                           |        |          |      |
| Add subgroups jointly or stratify estimates when sample size and biology warrant                                                                                  |        |          |      |
| Check and report model convergence diagnostics ($\hat{R}$, ESS, divergences, traces, or Hessian)                                                                  |        |          |      |

## Table 2: Reporting Items

| Item                                                                                                             | Status | Location | Note |
|:---------------------------------------------------------------------------------------------------------------- |:------:|:-------- |:---- |
| Report measures of central tendency (mean and median) and variability (SD, variance, or dispersion)              |        |          |      |
| Report full quantile grid (`2.5%, 5%, 25%, 50%, 75%, 95%, 97.5%, 99%`)                                           |        |          |      |
| Report fitted parameters for all candidate probability distributions with explicit PDF/parameterisation          |        |          |      |
| Report uncertainty (90% or 95% CIs or CrIs, clearly defined, and export joint posterior draws for Bayesian fits) |        |          |      |
| Report study sample characteristics ($N$, demographics, exposure routes, censoring/truncation counts)            |        |          |      |
| Report epidemic curve (or growth rate $r$) and active control measures during data collection                    |        |          |      |
| Provide de-identified linelist schema/data and documented reproducible code                                      |        |          |      |

## Table 3: Delay-Specific Items (Include Applicable Rows)

| Item                                                                                                                          | Status | Location | Note |
|:----------------------------------------------------------------------------------------------------------------------------- |:------:|:-------- |:---- |
| Incubation period: investigate multiple or disjoint possible exposures (span window or disjoint exposure model)               |        |          |      |
| Serial interval: check negative serial intervals (keep signed ordering with real-line family, or justify removal or reversal) |        |          |      |
| Serial interval: investigate multiple possible infectors (restrict to high-confidence pairs and run all-pairs sensitivity)    |        |          |      |
