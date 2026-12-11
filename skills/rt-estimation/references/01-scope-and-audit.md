# Stage 1: Scope and Data Audit

Read [gostic-best-practices.md](gostic-best-practices.md) and [delay-handoff-contract.md](delay-handoff-contract.md) before starting.
Confirm the analysis goal, the path to the observed incidence series, and any upstream delay or nowcast files.
Do not write model code or open `assets/fixtures/reference/` during this stage.

## Steps

1. **Define the target estimand**.
   Record whether the analysis targets the instantaneous reproduction number $R_t$ (recommended for real-time tracking), the retrospective case reproduction number $R_c$, or the exponential growth rate $r_t$.
   Route to `growth-rate-estimation` when a generation-interval-free exponential growth rate $r_t$ is the primary estimand.
   Never conflate $R_t$ with $r_t$ or with raw case ratios $C_t / C_{t-1}$.
2. **Classify the incidence stream and time axis**.
   Identify the observation event (`infection`, `symptom_onset`, `test_specimen`, `report_date`, `hospitalisation`, or `death`).
   Confirm the time unit (daily or weekly) and whether counts are indexed by report date or by a reference date subject to incomplete reporting at cutoff $T$.
3. **Audit upstream delay inputs**.
   Ingest upstream generation intervals from `transmission-pairs` Stage 5 (`gi-handoff.json`) and clinical or reporting delays from `delay-distribution` Stage 5 via [delay-handoff-contract.md](delay-handoff-contract.md).
   Record the generation-interval (GI) source (`literature`, `SI_proxy_with_variance_caveat`, or `infection_time_pairs`), maximum lag $L$, and confirm day-0 mass is zero (`g_0 = 0`, lags `1..L`, summing to `1`).
   Record the infection-to-observation delay PMF (`w_0..w_{L_w-1}`, lag-0-first, summing to `1`) and note whether it combines multiple delays such as incubation plus onset-to-report.
   If counts are indexed by reference date near cutoff $T$, record the reporting-delay CDF $F_{\text{rep}}(T - t)$ or ingest completed-count draws from `nowcasting` Stage 5.
4. **Run the six-part data audit**.
   - *Missingness and zeros*: check missing dates, zero-count stretches, and backfill spikes.
   - *Periodicity*: check for day-of-week or holiday reporting cycles such as weekend dips and Monday peaks.
   - *Real-time right edge*: compare cutoff $T$ against the upper tail of the observation and reporting delays to judge which recent days are right-truncated or partially informed.
   - *Ascertainment stability*: check for testing policy shifts, case-definition changes, or reporting backlogs that create time-varying ascertainment $\alpha_t$.
   - *Count scale*: note small counts where discrete noise dominates, or large waves where susceptible depletion or importations matter.
   - *Stratification*: record whether multiple regions, age groups, or data streams ($S > 1$) share transmission dynamics.
   Stop and ask the user if the date type is unknown, no plausible GI or delay source exists, or unlabelled reporting backlogs invalidate daily counts.

Log `## Stage 1` in `rt-analysis-log.md` with the estimand, incidence stream type, GI and delay metadata, truncation status, and six-part audit findings, then open [02-specification.md](02-specification.md).
