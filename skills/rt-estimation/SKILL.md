---
name: rt-estimation
description: Guides method-neutral estimation and verification of the time-varying reproduction number (Rt) from delayed epidemiological incidence series using renewal equations, observation convolution, right-truncation handling, and canonical static fixtures. Use when estimating Rt, auditing Rt code, or mapping delayed cases to latent infections. Do not use for estimating delay distributions from linelist pairs (use delay-distribution), standalone reporting-triangle nowcasting (use nowcasting), or standalone forecast scoring (use forecast-evaluation).
---

# Time-Varying Reproduction Number ($R_t$) Estimation

Follow the five sequential stages in order, tracking gate outputs in `rt-analysis-log.md`.
Read only the current stage file.
Never pre-load later stages or `assets/fixtures/reference/tier2/` before committing blind Stage 03 fits.

## Sequential Stage Router

1. **Scope and data audit** (always start here): read [01-scope-and-audit.md](references/01-scope-and-audit.md).
2. **Model specification and scaling**: read [02-specification.md](references/02-specification.md) once Stage 1 is logged.
3. **Canonical fixture verification**: read [03-verify-canonical.md](references/03-verify-canonical.md) once Stage 2 is logged.
4. **Fit, diagnostics, and criticism**: read [04-fit-and-diagnose.md](references/04-fit-and-diagnose.md) once Stage 3 passes.
5. **Checklist reporting and handoff**: read [05-report-and-handoff.md](references/05-report-and-handoff.md) once Stage 4 is logged.

Fast-entry to Stage 03 (code verification only) or Stage 05 (report audit only) is allowed after logging minimal Stage 01–02 prerequisites in `rt-analysis-log.md`.

## On-Demand References

- Epidemiological pitfalls and Gostic et al. (2020) rules (read at Stage 01): [gostic-best-practices.md](references/gostic-best-practices.md).
- Delay-distribution and nowcasting handoff contract (read at Stage 01 and Stage 05): [delay-handoff-contract.md](references/delay-handoff-contract.md).
- Auditable 12-item $R_t$ checklist (read at Stage 05): [rt-checklist.md](references/rt-checklist.md).
- Opt-in EpiAware Julia package mapping (read at Stage 02 only if using EpiAware Julia tools): [epiaware-tools.md](references/epiaware-tools.md).
- Fixture schemas and applicability triggers (read at Stage 02, zero ground truth): [README.md](assets/fixtures/README.md).

## Fixture Integrity Check

Before running Stage 03 verification, check that `shasum -a 256 assets/fixtures/SHA256SUMS` matches `48fb376ebc1797a902f2d58deea35971f9ac08d11a09df11670706a24039916a` and run `shasum -a 256 -c SHA256SUMS` inside `skills/rt-estimation/assets/fixtures/`.
Never modify files under `assets/fixtures/`.
