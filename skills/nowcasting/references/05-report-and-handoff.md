# Stage 5: Checklist Reporting and Handoff

## Entry Gate

Verify that `nowcast-analysis-log.md` records completed Stage 4 diagnostics, PPCs, and retrospective evaluation findings.
Read [nowcasting-checklist.md](nowcasting-checklist.md) and [handoff-contracts.md](handoff-contracts.md).

## Steps

1. **Complete the auditable nowcasting checklist**.
   Produce the four-column table (`Item | Status | Location | Note`) from [nowcasting-checklist.md](nowcasting-checklist.md) using `✅`, `🟡`, or `❌`.
   Err on `🟡` whenever an assumption is partially verified or relies on visual inspection alone.
   Include an honest comparison showing both unadjusted observed-to-date counts and nowcasted counts so readers see the exact magnitude of the right-truncation adjustment.
2. **Document explicit limitations and out-of-scope risks**.
   State clearly which real-world complications were audited or left unmodelled: negative revisions or backfill deletions, tail mass beyond `max_delay_D`, changing `D` during the series, non-weekly holiday reporting closures, missing reference dates, batched weekly reporting, or shifting ascertainment.
   Note explicitly that passing `N1`–`N3` verifies core triangle mechanics but does not guarantee immunity to those unmodelled real-world complications.
3. **Export uncertainty-preserving nowcast outputs**.
   Export both the full joint posterior draw table (`draw_id, reference_date, count`, plus `stratum` if stratified) and the standard quantile summary grid (`0.01, 0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99`) matching [handoff-contracts.md](handoff-contracts.md).
   Record companion metadata (`cutoff_date`, `max_delay_D`, `estimand`, `delay_indexing`, `model_version`).
4. **Execute downstream handoff safely**.
   - **Into `rt-estimation`**: never pass only the nowcast median as fixed data (this creates severe right-edge overconfidence).
     Use one of the three valid routes in [handoff-contracts.md](handoff-contracts.md): a joint model, passing completeness $F_t$ and its uncertainty into the $R_t$ observation likelihood, or refitting / importance-weighting across full nowcast draws.
     Warn explicitly against double-correcting for reporting delay if `rt-estimation` already truncates or convolves the same reporting delay.
   - **Into `forecast-evaluation`**: hand off retrospective multi-vintage nowcast draw tables together with the declared model-independent matured truth definition.

## Exit Gate

Append the completed checklist table, limitations statement, and exported file paths to `nowcast-analysis-log.md`.
Nowcasting workflow complete.
