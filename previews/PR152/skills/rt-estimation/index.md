# Time-Varying Reproduction Number ($R_t$) Estimation

> - **Skill**: `rt-estimation`
>
> - **Description**: Guides method-neutral estimation and verification of the time-varying reproduction number (Rt) from delayed epidemiological incidence series using renewal equations, observation convolution, right-truncation handling, and canonical static fixtures. Use when estimating Rt, auditing Rt code, or mapping delayed cases to latent infections. Do not use for estimating delay distributions from linelist pairs (use delay-distribution), standalone reporting-triangle nowcasting (use nowcasting), or standalone forecast scoring (use forecast-evaluation).
>
> - **Licence**: MIT
>
> - **Source**: [`skills/rt-estimation/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/rt-estimation/SKILL.md)
>
> - **Fixtures**: [Fixture catalogue](../../reference/fixture-catalogue.md) and [`skills/rt-estimation/assets/fixtures/`](https://github.com/EpiAware/skills/tree/main/skills/rt-estimation/assets/fixtures)
>
>

Follow Stages 1 to 5 in order and append each stage summary to `rt-analysis-log.md`. Read only the current stage file. Never open `assets/fixtures/reference/tier2/` before committing blind Stage 3 fits.

## Sequential Stage Router
1. **Scope and data audit** (start here): read [01-scope-and-audit.md](01-scope-and-audit.md).

2. **Model specification and scaling**: read [02-specification.md](02-specification.md) once Stage 1 is logged.

3. **Canonical fixture verification**: read [03-verify-canonical.md](03-verify-canonical.md) once Stage 2 is logged.

4. **Fit, diagnostics, and criticism**: read [04-fit-and-diagnose.md](04-fit-and-diagnose.md) once Stage 3 passes.

5. **Checklist reporting and handoff**: read [05-report-and-handoff.md](05-report-and-handoff.md) once Stage 4 is logged.

Fast-entry to Stage 3 (code verification only) or Stage 5 (report audit only) is allowed after logging minimal Stage 1 and 2 prerequisites in `rt-analysis-log.md`.

## On-Demand References
- Epidemiological pitfalls and Gostic et al. (2020, [doi:10.1371/journal.pcbi.1008409](https://doi.org/10.1371/journal.pcbi.1008409)) rules (read at Stage 1): [gostic-best-practices.md](gostic-best-practices.md).

- Delay-distribution and nowcasting handoff contract (read at Stages 1 and 5): [delay-handoff-contract.md](delay-handoff-contract.md).

- Auditable 12-item $R_t$ checklist (read at Stage 5): [rt-checklist.md](rt-checklist.md).

- Fixture schemas and applicability triggers (read at Stage 2, zero ground truth): [README.md](https://github.com/EpiAware/skills/blob/main/skills/rt-estimation/assets/fixtures/README.md).

## Fixture Integrity Check

Before running Stage 3 verification, check that `shasum -a 256 assets/fixtures/SHA256SUMS` matches `a8861240505c021491c5d4726b55e251e5d46d9a93af9cd06919cea22a77633f` and run `shasum -a 256 -c SHA256SUMS` inside `skills/rt-estimation/assets/fixtures/`. Never modify files under `assets/fixtures/`.
