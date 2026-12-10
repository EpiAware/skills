# Auditable $R_t$ Estimation and Reporting Checklist

Use this four-column table in Stage 05 (`rt-analysis-log.md` and final report).
Assign `✅` (fully verified in code and output), `🟡` (partially met, approximate, or checked via sensitivity only), or `❌` (not met).
Err on `🟡` whenever an assumption is approximate.

| # | Item | Status | Location | Note |
|---|---|---|---|---|
| 1 | Target estimand explicitly defined (instantaneous $R_t$ vs case $R_c$ vs growth rate $r_t$) | 🟡 | | |
| 2 | Generation interval lag-1-first (`g_0 = 0`, sums to `1`), GI source recorded, and SI-as-GI bias noted | 🟡 | | |
| 3 | Infection-to-observation delay modelled via forward convolution or regularised deconvolution (no report-date fitting or mean-date shifting) | 🟡 | | |
| 4 | GI and observation-delay parameter uncertainty propagated or tested via Stage 04 sensitivity (note: Stage 03 fixed-PMF fixtures do not test this) | 🟡 | | |
| 5 | Real-time right-edge information decay or right-truncation completeness handled without plug-in variance collapse | 🟡 | | |
| 6 | Strictly positive $R_t$ support with temporal smoothness prior or regulariser (no negative $R_t$ or unsmoothed daily ratios) | 🟡 | | |
| 7 | Observation overdispersion modelled (Negative Binomial or justified equivalent, verified NB2 parameterisation) | 🟡 | | |
| 8 | Day-of-week periodicity, holiday effects, and time-varying ascertainment audited and modelled or listed as limitations | 🟡 | | |
| 9 | Pre-$t=1$ seeding history explicitly modelled (no zero-history startup bias) | 🟡 | | |
| 10 | Algorithmic and statistical scaling across $T$, $L$, and $S$ checked without hierarchical funnel collapse | 🟡 | | |
| 11 | Stage 03 fixtures passed, plus real-data prior-predictive check, convergence diagnostics, and observed-scale visual PPCs | 🟡 | | |
| 12 | Full quantile grid (`2.5%` to `97.5%`), $P(R_t > 1)$, infection-day alignment, and right-edge caveats reported | 🟡 | | |
