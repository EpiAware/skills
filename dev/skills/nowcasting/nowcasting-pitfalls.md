# Reporting-Triangle Pitfalls

## 1. Unconditioned Empirical Delay Bias

Never compute delay PMFs from raw column sums ($\sum_t n_{t,d} / \sum_{t,d'} n_{t,d'}$) or by averaging row proportions across incomplete rows. Recent rows only observe short delays, and during epidemic growth they contain most of the observed cases. Raw column sums overweight $d = 0, 1, 2$, overestimate completeness $F_s$, and cause severe under-nowcasting (`N1` negative control). Always condition on the available reporting horizon $T - t$ (using conditioned right-truncated delay ratios, joint observed-cell likelihoods over $t + d \le T$, or mature rows $t \le T - D$ when stationary).

## 2. `max_delay` Off-by-One and Beyond-`D` Tail

Delays are 0-indexed (`d = 0, 1, ..., D`), which corresponds to `D + 1` delay classes. Passing `D` to a library that expects the number of delay classes quietly drops delay `D`. Always state whether the estimand is the completed count within `D` ($N_t = \sum_{d=0}^D n_{t,d}$) or an unbounded eventual count, and inspect mature rows ($t \le T - D$) for late reports beyond `D`. Ensure that any truncation and renormalisation of the delay distribution matches the declared estimand.

## 3. Report-Date vs Reference-Date Axis Confusion
- **Report-date effects** (weekend lab closures, holiday reporting pauses, Monday backlogs) act along diagonals of constant report date $s = t + d$ ([Günther et al. 2021](https://doi.org/10.1002/bimj.202000112), [Wolffram et al. 2023](https://doi.org/10.1371/journal.pcbi.1011394)). Ignoring a weekend reporting dip at a Sunday cutoff produces a phantom epidemic collapse (`N2` negative control).

- **Reference-date delay drift** (surveillance backlogs or faster pipelines developing over time) acts along rows of reference date $t$ (cohort indexing, conserving total reported cases per cohort). Pooling an entire series under a stationary delay during a backlog mistakes slower reporting for declining incidence (`N3` negative control).

- **Reference-date weekday effects** (fewer people seeking tests or presenting to clinics at weekends) belong in the latent incidence or ascertainment model, not the reporting-delay model.

## 4. Poisson Under-Dispersion and Missing Observed-to-Date Conditioning

Surveillance counts almost always exhibit extra-Poisson variance across cells and horizons. A Poisson observation model produces prediction intervals several times too narrow (`N1` negative control), causing severe under-coverage and poor proper scores even when point nowcasts are unbiased. Always construct completed-count nowcasts by keeping observed cells fixed and predicting only unobserved cells ($N_t = N_t^{\text{obs}} + N_t^{\text{miss}}$) so predictive quantiles never fall below $N_t^{\text{obs}}$. Handle very small completeness ($F_t \to 0$) and zero observed-to-date counts explicitly so ratio-based nowcasts do not collapse to zero or explode in variance.

## 5. Out-of-Scope Real-World Complications

Passing canonical fixtures `N1`–`N3` verifies core triangle logic but does not test the following real-world issues, which must be audited in Stages 1 and 4:
- negative revisions or backfill deletions in incremental counts;

- substantial reporting mass beyond `max_delay_D` or changing `D` during the series;

- non-weekly holiday reporting closures and irregular batched (weekly-only) reporting;

- reported cases with missing reference dates;

- sparse multi-stratum triangles requiring hierarchical pooling.
