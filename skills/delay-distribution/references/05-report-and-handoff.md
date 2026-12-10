---
stage: 05-report-and-handoff
requires: delay-analysis-log.md#stage-04
produces: delay-analysis-log.md#stage-05
next: none
---

# Stage 05: Checklist Reporting and Downstream Handoff

Produce a transparent, Charniga-compliant report and export uncertainty-preserving delay artefacts for downstream epidemic models.
Load [charniga-checklist.md](charniga-checklist.md) and [downstream-handoff.md](downstream-handoff.md).

## Entry Gate

- Verify `delay-analysis-log.md` contains a passing `## Stage 04` record with converged fits and visual PPCs.

## Steps

1. **Report core estimates and full quantile grid (Charniga Table 2)**.
   - Report central tendency (mean and median) and spread (SD and variance or dispersion) with 90% or 95% confidence or credible intervals, stating interval definitions explicitly.
   - Report the full quantile grid (`2.5%, 5%, 25%, 50%, 75%, 95%, 97.5%, 99%`) with uncertainty intervals.
   - Report fitted parameters for all candidate families together with explicit density definitions (Gamma shape, scale, and rate, plus LogNormal `meanlog` and `sdlog`).
   - Where right truncation applies, report both truncation-adjusted and truncation-unadjusted estimates side by side.
2. **Report study context and limitations**.
   - State sample size $N$, censoring/truncation counts, demographic or exposure breakdown, epidemic curve or growth-rate context, and active control measures.
   - Document unmodelled biases noted in Stage 01 (e.g. susceptible depletion, coprimary pairs, disjoint exposure windows, MNAR reporting, small-$N$ prior sensitivity).
   - Provide de-identified linelist schema and reproducible code pointers (linked to epidemic timing where privacy permits).
3. **Complete the auditable Charniga Tables 2 and 3 checklist**.
   - Fill every row of the four-column table (`Item | Status | Location | Note`) in [charniga-checklist.md](charniga-checklist.md) using `✅`, `🟡`, or `❌`.
   - Err honestly on `🟡` when an item is only partially met (for example, missing joint posterior export or unmodelled multiple exposures) rather than inflating compliance.
4. **Export downstream handoff artefacts per [downstream-handoff.md](downstream-handoff.md)**.
   - Export a machine-readable JSON metadata file stating family, explicit parameterisation, truncation bound $D$, indexing convention (`0`-indexed observation PMF versus `1`-indexed generation-time PMF with zero day-0 mass), and GI-versus-SI proxy caveat if applicable.
   - Export joint posterior parameter draws CSV (or MLE point estimate + covariance matrix) so downstream `rt-estimation`, `nowcasting`, and `severity-estimation` workflows can propagate delay uncertainty.

## Exit Gate

Append `## Stage 05` to `delay-analysis-log.md` containing the completed Charniga checklist table, key estimate summary, limitations, and paths to exported handoff files.
The delay-distribution workflow is complete.
