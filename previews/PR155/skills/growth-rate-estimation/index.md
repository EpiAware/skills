# Growth-Rate Estimation

> - **Skill**: `growth-rate-estimation`
>
> - **Description**: Estimate time-varying epidemic growth rates r(t), doubling or halving times, and discrete Wallinga-Lipsitch reproduction numbers R(t) from incidence count series across any language or smoothing method, handling overdispersion and real-time right truncation. Do not use for full renewal-equation Rt modelling with observation-delay convolution (use rt-estimation), reporting-triangle nowcasting (use nowcasting), or linelist delay and generation-interval estimation (use delay-distribution or transmission-pairs).
>
> - **Licence**: MIT
>
> - **Source**: [`skills/growth-rate-estimation/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/growth-rate-estimation/SKILL.md)
>
> - **Fixtures**: [Fixture catalogue](../../reference/fixture-catalogue.md) and [`skills/growth-rate-estimation/assets/fixtures/`](https://github.com/EpiAware/skills/tree/main/skills/growth-rate-estimation/assets/fixtures)
>
>

Guide time-varying epidemic growth-rate estimation `r(t)` and discrete Wallinga and Lipsitch `r(t)`-to-`R(t)` conversion without coupling to a specific language or package. Maintain `growth-rate-analysis-log.md` in the user's project to record stage decisions, fixture verification results, and diagnostics.

## Workflow Stages

Execute these five stages in order and read only the active stage file:
1. [Stage 1: Scope and Data Audit](01-scope-and-audit.md)

2. [Stage 2: Specification and Scaling](02-specification-and-scaling.md)

3. [Stage 3: Canonical Verification](03-verify-canonical.md)

4. [Stage 4: Fitting and Criticism](04-fit-and-diagnose.md)

5. [Stage 5: Reporting and Handoff](05-report-and-handoff.md)

## Supporting References
- [Growth-Rate Estimation Pitfalls](growth-rate-pitfalls.md)

- [Growth-Rate Reporting Checklist](growth-rate-checklist.md)

- [Handoff Contracts](handoff-contracts.md)

## Fixture Integrity

Before running Stage 3 verification, run `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` and confirm the `SHA256SUMS` digest equals `eb6ac3e37586269b1556985e9a881a3f0f2d6f2d2ee062f6e3a9627d3db84285`.
