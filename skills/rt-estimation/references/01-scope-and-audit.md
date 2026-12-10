---
stage: 1
requires: []
produces:
  - rt-analysis-log.md#stage-1
next: references/02-specification.md
references:
  - references/gostic-best-practices.md
  - references/delay-handoff-contract.md
---

# Stage 01: Scope and Data Audit

Read `references/gostic-best-practices.md` and `references/delay-handoff-contract.md` before running this stage.

## Entry Gate

Confirm the user's analysis goal, the path to the observed incidence series, and any upstream delay or nowcast files.
Do not write model code or read `assets/fixtures/reference/` during this stage.

## Steps

1. **Define the target estimand**.
   Record whether the analysis targets the instantaneous reproduction number $R_t$ (recommended for real-time tracking), the retrospective case reproduction number $R_c$, or the exponential growth rate $r_t$.
   Route to `growth-rate-estimation` when a generation-interval-free exponential growth rate $r_t$ is the primary estimand.
   Never conflate $R_t$ with $r_t$ or with raw case ratios $C_t / C_{t-1}$.
2. **Classify the incidence stream and time axis**.
   Identify the observation event (`infection`, `symptom_onset`, `test_specimen`, `report_date`, `hospitalisation`, or `death`).
   Confirm the time unit (daily vs weekly) and record whether counts are indexed by report date or by a reference date subject to incomplete reporting at the cutoff date $T$.
3. **Audit upstream delay inputs**.
   Ingest upstream generation intervals from `transmission-pairs` Stage 05 (`gi-handoff.json`) and clinical or reporting delays from `delay-distribution` Stage 05 via `references/delay-handoff-contract.md`.
   Record the generation-interval (GI) source (`literature`, `SI_proxy_with_variance_caveat`, or `infection_time_pairs`), its maximum lag $L$, and confirm day-0 mass is zero (`g_0 = 0`, lags `1..L`, summing to `1`).
   Record the infection-to-observation delay PMF (`w_0..w_{L_w-1}`, lag-0-first, summing to `1`) and note whether it combines multiple delays (e.g. incubation plus onset-to-report).
   If counts are indexed by reference date near cutoff $T$, record the reporting-delay CDF $F_{\text{rep}}(T - t)$ or ingest completed-count draws from `nowcasting` Stage 05.
4. **Run the six-part data audit**.
   - *Missingness and zeros*: check missing dates, zero-count stretches, and backfill spikes.
   - *Periodicity*: test for day-of-week or holiday reporting cycles (e.g. weekend dips and Monday peaks).
   - *Real-time right edge*: compare the data cutoff date $T$ against the upper tail of the observation and reporting delays to judge which recent days are right-truncated or partially informed.
   - *Ascertainment stability*: check for testing policy shifts, case-definition changes, or reporting backlogs that create time-varying ascertainment $\alpha_t$.
   - *Count scale*: note small counts where discrete noise dominates, or large waves where susceptible depletion or importations matter.
   - *Stratification*: record whether multiple regions, age groups, or data streams ($S > 1$) share transmission dynamics.

## Stop or Loop Rules

Stop and ask the user if the observation stream date type (report date vs reference date) is unknown, if no plausible GI or delay source exists, or if severe unlabelled reporting backlogs invalidate daily counts.

## Exit Gate

Create or update `rt-analysis-log.md` in the user's project with a `## Stage 1` section recording the estimand, incidence stream type, GI source and PMF metadata, observation-delay PMF metadata, truncation status, and six-part audit findings.
Proceed to `references/02-specification.md`.
