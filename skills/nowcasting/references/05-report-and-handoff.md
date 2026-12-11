# Stage 5: Checklist Reporting and Handoff

Prerequisite: `## Stage 4` in `nowcast-analysis-log.md` with convergence metrics, triangle PPCs, and retrospective evaluation findings.
Load [nowcasting-checklist.md](nowcasting-checklist.md) and [handoff-contracts.md](handoff-contracts.md).

## Steps

1. **Complete the auditable nowcasting checklist**.
   Fill every row of the four-column table (`Item | Status | Location | Note`) in [nowcasting-checklist.md](nowcasting-checklist.md) using `✅`, `🟡`, or `❌`.
   Err on `🟡` whenever an assumption is partially verified or relies on visual inspection alone.
   Present unadjusted observed-to-date counts alongside nowcasted counts so readers see the exact magnitude of the right-truncation adjustment.
2. **Document explicit limitations**.
   State which complications from [nowcasting-pitfalls.md](nowcasting-pitfalls.md) Section 5 were audited or left unmodelled.
   Note that passing `N1`–`N3` verifies core triangle mechanics but does not guarantee immunity to those unmodelled complications.
3. **Export uncertainty-preserving nowcast outputs**.
   Export the joint posterior draw table (`draw_id, reference_date, count`, plus `stratum` if stratified), the standard quantile grid (`0.01, 0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99`), and companion metadata per [handoff-contracts.md](handoff-contracts.md).
4. **Execute downstream handoff safely**.
   - **Into `rt-estimation`**: never pass only the nowcast median as fixed data, because this causes severe right-edge overconfidence.
     Follow one of the three valid routes in [handoff-contracts.md](handoff-contracts.md) and guard against double-correcting the reporting delay.
   - **Into `forecast-evaluation`**: hand off retrospective multi-vintage nowcast draw tables together with the declared model-independent matured truth definition.

Log `## Stage 5` in `nowcast-analysis-log.md` with the completed checklist table, limitations statement, and exported file paths.
