---
stage: 5
requires:
  - rt-analysis-log.md#stage-4
produces:
  - rt-analysis-log.md#stage-5
next: null
references:
  - references/rt-checklist.md
  - references/delay-handoff-contract.md
---

# Stage 05: Checklist Reporting and Handoff

## Entry Gate

Verify that `rt-analysis-log.md` contains a completed `## Stage 4` diagnostics and sensitivity record.

## Steps

1. **Complete the auditable checklist**.
   Fill out every row of the five-column table (`# | Item | Status | Location | Note`) in `references/rt-checklist.md`.
   Use `✅` (fully verified in code and output), `🟡` (partially met, approximate, or sensitivity-only), or `❌` (not met).
   Err on `🟡` whenever an assumption is approximate, such as substituting a serial interval for a generation interval or using fixed delay PMFs without uncertainty propagation.
2. **State right-edge interpretation and unmodelled limitations**.
   Mark the recent right-edge window (typically the last mean observation delay days, or all days where $F_{\text{rep}}(T - t) < 0.9$) visually and in prose as prior-influenced or truncation-adjusted.
   Document unmodelled epidemiological confounders explicitly: time-varying ascertainment $\alpha_t$, reporting backlogs, case-definition changes, imported cases, or unmodelled susceptible depletion.
   State explicitly that passing Stage 03 fixed-PMF fixtures verifies core renewal and delay mechanics but does not validate external GI or delay accuracy.
3. **Present uncertainty without median anchoring**.
   Plot $R_t$ and incidence series with nested 30%, 60%, and 90% credible ribbons and no median line, overlaid with 50 to 100 faint thinned posterior trajectory draws.
   Cap the $R_t$ y-axis at a sensible upper bound that keeps $R_t = 1$ clearly visible.
   When pairing weekly case volume with transmission, draw a `cases vs R_t` phase quadrant plot using a `pseudolog10` weekly cases x-axis, an end-of-week $R_t$ y-axis, and a dashed $R_t = 1$ rule.
   Show previous to current to 1-week forecast trajectory arrows on the quadrant plot with credible interval crosses or bands rather than bare point medians.
   When multiple observation streams inform latent $R_t$, overlay per-stream $R_t$ ribbons against the joint-model ribbon so agreement and conflict stay visible.
4. **Export standardised outputs**.
   Write `rt_posterior.csv` matching `references/delay-handoff-contract.md`:
   - Required columns: `day_or_date,rt_q01,rt_q025,rt_q05,rt_q25,rt_q50,rt_q75,rt_q95,rt_q975,rt_q99,prob_rt_gt_1,infections_q50,infections_q025,infections_q975`.
   - Optional columns: `growth_rate_q50,growth_rate_q025,growth_rate_q975,is_right_edge`.
   Export raw posterior draws (`rt_draws.csv` and `predicted_cases_draws.csv`) when handing off to `forecast-evaluation` or downstream scenario models.
5. **Verify export integrity**.
   Confirm all quantiles are finite, strictly positive, and monotonically ordered (`q01 <= q025 <= q05 <= q25 <= q50 <= q75 <= q95 <= q975 <= q99`), and that dates align strictly with infection days rather than observation days.

## Exit Gate

Append `## Stage 5` to `rt-analysis-log.md` with the completed `rt-checklist.md` table, limitations note, and verified export file paths.
Present a concise summary pointing to the report, checklist, and exported CSV files.
