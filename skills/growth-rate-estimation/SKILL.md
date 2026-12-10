---
name: growth-rate-estimation
description: >
  Estimate time-varying epidemic growth rates r(t), doubling or halving times,
  and discrete Wallinga-Lipsitch reproduction numbers R(t) from incidence count
  series across any language or smoothing method, handling overdispersion and
  real-time right truncation. Do not use for full renewal-equation Rt modelling
  with observation-delay convolution (use rt-estimation), reporting-triangle
  nowcasting (use nowcasting), or linelist delay and generation-interval
  estimation (use delay-distribution or transmission-pairs).
license: MIT
---

# Growth-Rate Estimation

Guide time-varying epidemic growth-rate estimation `r(t)` and discrete Wallinga and Lipsitch `r(t)`-to-`R(t)` conversion without coupling to a specific language or package.
Maintain `growth-rate-analysis-log.md` in the user's project to record stage decisions, fixture verification results, and diagnostics.

## Workflow Stages

Execute these five stages in order and read only the active stage file:

1. [Stage 1: Scope and Data Audit](references/01-scope-and-audit.md)
2. [Stage 2: Specification and Scaling](references/02-specification-and-scaling.md)
3. [Stage 3: Canonical Verification](references/03-verify-canonical.md)
4. [Stage 4: Fitting and Criticism](references/04-fit-and-diagnose.md)
5. [Stage 5: Reporting and Handoff](references/05-report-and-handoff.md)

## Supporting References

- [Growth-Rate Estimation Pitfalls](references/growth-rate-pitfalls.md)
- [Growth-Rate Reporting Checklist](references/growth-rate-checklist.md)
- [Handoff Contracts](references/handoff-contracts.md)

## Fixture Integrity

Before running Stage 3 verification, run `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` and confirm the `SHA256SUMS` digest equals `4916d36b4555fe36cc65ff6293fde39da67e6079675ebb7047938e99f55e12c0`.
