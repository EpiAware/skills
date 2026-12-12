# Stage 5: Checklist Reporting and Downstream Handoff

Prerequisite: passing `## Stage 4` in `delay-analysis-log.md` with converged fits and observed-scale visual PPCs. Load [charniga-checklist.md](charniga-checklist.md) and [downstream-handoff.md](downstream-handoff.md).

## Steps
1. **Report core estimates and the full quantile grid (Charniga Table 2)**.
    - Report central tendency (mean and median) and spread (SD and variance or dispersion) with clearly defined 90% or 95% confidence or credible intervals.

    - Report the full quantile grid (`2.5%, 5%, 25%, 50%, 75%, 95%, 97.5%, 99%`) with uncertainty intervals.

    - Report fitted parameters for every candidate family with explicit density definitions (Gamma shape, scale, and rate; LogNormal `meanlog` and `sdlog`).

    - Where right truncation applies, present truncation-adjusted and unadjusted estimates side by side.

2. **Report study context and limitations**.
    - State sample size $N$, censoring or truncation counts, demographic and exposure breakdown, epidemic curve or growth-rate context, and active control measures.

    - Document unmodelled biases logged in Stage 1 (susceptible depletion, coprimary pairs, disjoint exposure windows, MNAR reporting, and small-$N$ prior sensitivity).

    - Provide de-identified linelist schema and reproducible code pointers linked to epidemic timing where privacy permits.

3. **Complete the auditable Charniga checklist**.
    - Fill every applicable row of the four-column table (`Item | Status | Location | Note`) in [charniga-checklist.md](charniga-checklist.md) using `✅`, `🟡`, or `❌`.

    - Err honestly on `🟡` when an item is only partially met rather than inflating compliance.

4. **Export downstream handoff artefacts**.
    - Follow [downstream-handoff.md](downstream-handoff.md) to export `delay-handoff.json` and joint posterior draws (or MLE plus covariance) for downstream `rt-estimation`, `nowcasting`, and `severity-estimation` pipelines.

Log `## Stage 5` in `delay-analysis-log.md` with the completed checklist table, estimate summary, limitations, and exported handoff paths.
