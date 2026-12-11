# Stage 1: Scope and Reporting-Triangle Audit

Confirm the user's goal is real-time nowcasting of incomplete surveillance counts by reference date.
Route raw uncleaned case linelists to `linelist-data-audit` before building the reporting triangle.
Create `nowcast-analysis-log.md` in the user's project if it does not exist.

## Steps

1. **Define the target estimand**.
   Record the reference event (symptom onset, specimen date, or admission), the report event (database entry or publication), the discrete time step, and the analysis cutoff date `T`.
   Record the maximum modelled delay `D` and state whether the estimand is the completed count within `D` ($N_t = \sum_{d=0}^D n_{t,d}$) or an unbounded eventual count.
   Audit mature rows ($t \le T - D$) to quantify any empirical reporting tail beyond `D`.
2. **Audit the reporting triangle** `(reference_date, report_date, delay, count)`.
   Verify 0-indexed delay `delay = report_date - reference_date` spanning `d = 0..D` (`D + 1` delay classes).
   Confirm every observed cell with $t + d \le T$ is present and zero-filled, while every future cell with $t + d > T$ is marked missing rather than zero.
   Check incremental counts derived from cumulative snapshots for negative revisions or backfill deletions, and document how any negative cells are handled before fitting.
   Stop if `report_date < reference_date` rows exist without an agreed cleaning rule, if cutoff `T` is ambiguous, or if future cells were zero-filled.
3. **Inspect empirical reporting structure**.
   Plot or tabulate empirical cumulative reporting completeness by delay on mature rows, and inspect a heatmap of reporting fractions across reference date and report date.
   Check for report-date day-of-week dips, non-weekly holiday closures, time-varying delay drift or backlogs, reference-date weekday effects, and records with missing reference dates.
   Consult [nowcasting-pitfalls.md](nowcasting-pitfalls.md) if any anomaly appears.
4. **Check upstream delay handoff (optional)**.
   If using an external delay estimate from `delay-distribution` Stage 5, read [handoff-contracts.md](handoff-contracts.md).
   Never estimate a delay from a linelist and then re-estimate the delay from a reporting triangle built from the same cases.

Log `## Stage 1` in `nowcast-analysis-log.md` with the estimand, `T`, `D`, beyond-`D` tail check, negative-revision handling, detected reporting features, and upstream delay decision, then open [02-specification-and-scaling.md](02-specification-and-scaling.md).
