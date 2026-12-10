# Stage 5: Checklist Reporting and Downstream Handoff

Complete the auditable severity reporting checklist and export standardised estimates and posterior draws.
Record the checklist, limitations, and exported file paths under `## Stage 5` in `severity-analysis-log.md`.

## Steps

1. **Complete the auditable checklist**.
   Fill out every row of [references/severity-checklist.md](severity-checklist.md) using `✅` (fully verified in code and output), `🟡` (partially met, approximate, or sensitivity-only), or `❌` (not met).
   Err on `🟡` whenever an assumption is approximate, such as conditioning on a fixed delay PMF without uncertainty propagation.
2. **Report crude and delay-adjusted estimates side by side**.
   Present naive `D(T)/C(T)` (and `D(T)/(D(T)+R(T))` on linelist data) alongside delay-adjusted or competing-risks estimates with full uncertainty intervals (`2.5%, 5%, 25%, 50%, 75%, 95%, 97.5%`).
   Explain explicitly why crude ratios diverge from delay-adjusted estimates during epidemic growth or differential outcome delays.
3. **State ascertainment and stratification caveats honestly**.
   Separate symptomatic CFR, hospitalised HFR, and demography-adjusted IFR following [Verity et al. (2020)](https://doi.org/10.1016/S1473-3099(20)30243-7) and real-world linelist guidance in [bdbv-linelist-analysis](https://github.com/epiforecasts/bdbv-linelist-analysis).
   Highlight where relative CFR ratios across subgroups remain stable under constant under-reporting even when absolute CFR is uncertain per [Reich et al. (2012)](https://doi.org/10.1111/j.1541-0420.2011.01709.x).
4. **Export standardised downstream handoff files**.
   Write `severity_summary.csv` (`stratum,estimand,crude_cfr,adjusted_q025,adjusted_q05,adjusted_q25,adjusted_q50,adjusted_q75,adjusted_q95,adjusted_q975,relative_cfr_q50`) and `severity_draws.csv` (`draw_id,stratum,estimand,value`).
   When evaluating retrospective death forecasts or real-time severity updates, hand posterior draws off cleanly to `forecast-evaluation`.

## Exit Gate

Append `## Stage 5` to `severity-analysis-log.md` containing the completed checklist table, ascertainment caveats, and verified CSV export paths.
