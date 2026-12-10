# Stage 1: Scope and Reporting-Triangle Audit

## Entry Gate

Confirm the user's goal is real-time nowcasting of incomplete surveillance counts by reference date.
Route raw uncleaned case linelists to `linelist-data-audit` before building the reporting triangle.
Create `nowcast-analysis-log.md` in the user's project if it does not exist.

## Steps

1. **Define the target estimand**.
   Record the reference event (symptom onset, specimen date, or admission), the report event (database entry or publication), the discrete time step (typically daily), and the analysis cutoff date `T`.
   Record the maximum modelled delay `D` and state explicitly whether the target estimand is the completed count within `D` ($N_t = \sum_{d=0}^D n_{t,d}$) or an unbounded eventual count.
   Audit mature rows ($t \le T - D$) to quantify any empirical reporting tail beyond `D`.
2. **Audit the reporting triangle** `(reference_date, report_date, delay, count)`.
   Verify 0-indexed delay `delay = report_date - reference_date` (`d = 0..D`, which spans `D + 1` delay classes).
   Confirm every observed cell with $t + d \le T$ is explicitly present and zero-filled, while every future cell with $t + d > T$ is marked missing rather than zero.
   Check whether incremental counts derived from cumulative snapshots contain negative revisions or backfill deletions, and document how any negative cells are redistributed before fitting.
3. **Inspect empirical reporting structure**.
   Plot or tabulate empirical cumulative reporting completeness by delay on mature rows, and inspect a heatmap of reporting fractions across reference date and report date.
   Check for five real-world features: report-date day-of-week dips, non-weekly holiday closures, time-varying delay drift or backlogs, reference-date weekday effects, and records with missing reference dates.
   Consult [nowcasting-pitfalls.md](nowcasting-pitfalls.md) if any anomaly appears.
4. **Check upstream delay handoff (optional)**.
   If using an external delay estimate from `delay-distribution` Stage 5, read [handoff-contracts.md](handoff-contracts.md).
   Never estimate a delay from a linelist and then re-estimate the delay from a reporting triangle built from the same cases.

## Stop Rules

- Stop if `report_date < reference_date` rows exist without an agreed data-cleaning rule.
- Stop if the cutoff vintage `T` is ambiguous or if future cells ($t + d > T$) were filled with zeros.
- Stop if `D` is shorter than the bulk of mature reporting delays without documenting the beyond-`D` tail estimand.

## Exit Gate

Append the Stage 1 record (estimand, `T`, `D`, beyond-`D` tail check, negative-revision handling, detected reporting features, and upstream delay decision) to `nowcast-analysis-log.md`.
Proceed to [02-specification-and-scaling.md](02-specification-and-scaling.md).
