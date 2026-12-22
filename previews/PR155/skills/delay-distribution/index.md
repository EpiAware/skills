# Delay Distribution Estimation

> - **Skill**: `delay-distribution`
>
> - **Description**: Estimates epidemiological delay distributions (incubation period, serial interval, onset-to-event) from linelist data with double interval censoring, right truncation, right censoring, and growth-rate effects. Use when auditing delay data, specifying or verifying delay models in any language or inference method, fitting delay distributions, or reporting per Charniga et al. (2024). Do not use for raw linelist cleaning (use linelist-data-audit), transmission pairs or multi-infector clusters (use transmission-pairs), Rt estimation, nowcasting, or forecast scoring.
>
> - **Licence**: MIT
>
> - **Source**: [`skills/delay-distribution/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/delay-distribution/SKILL.md)
>
> - **Fixtures**: [Fixture catalogue](../../reference/fixture-catalogue.md) and [`skills/delay-distribution/assets/fixtures/`](https://github.com/EpiAware/skills/tree/main/skills/delay-distribution/assets/fixtures)
>
>

This skill guides tool- and method-neutral delay estimation grounded in Charniga et al. (2024, doi:10.1371/journal.pcbi.1012520). Every stage writes auditable outputs to `delay-analysis-log.md` in the user's project directory. Follow Stages 1 to 5 in order and read only the current stage file plus the reference guides its triggers request.

## Sequential Stages
1. Define the estimand, audit linelist data, and classify biases: [references/01-scope-and-audit.md](01-scope-and-audit.md).

2. Specify the latent delay, observation model, scaling, and fixture list: [references/02-specification-and-scaling.md](02-specification-and-scaling.md).

3. Verify the isolated delay module against static canonical fixtures before touching real data: [references/03-verify-canonical.md](03-verify-canonical.md).

4. Run prior-predictive checks, fit, diagnose, and compare families on real data: [references/04-fit-and-diagnose.md](04-fit-and-diagnose.md).

5. Complete the Charniga checklist and export downstream delay outputs: [references/05-report-and-handoff.md](05-report-and-handoff.md).

## Fast-Entry Rule

If the user asks only to verify existing delay code or audit reporting, enter at Stage 3 or Stage 5 after recording the Stage 1 and 2 prerequisites in `delay-analysis-log.md`. Those prerequisites are the estimand, ascertainment direction, censoring and truncation regime, candidate families, and module path.

## On-Demand Reference Guides
- Bias classification in Stage 1: [references/bias-decision-tree.md](bias-decision-tree.md).

- Parameter conversions, operation ordering, Jacobians, priors, and PPCs in Stages 2 and 4: [references/modelling-pitfalls.md](modelling-pitfalls.md).

- Fixture schema in Stage 3 before opening any CSV under `assets/fixtures/data/`: [assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/delay-distribution/assets/fixtures/README.md).

- Auditable Charniga Tables 2 and 3 checklist in Stage 5: [references/charniga-checklist.md](charniga-checklist.md).

- Downstream PMF, CDF, and posterior draw handoff contract in Stage 5: [references/downstream-handoff.md](downstream-handoff.md).

## Hard Guardrails
- Never open `assets/fixtures/reference/tier2/` before committing your Stage 3 blind fit outputs to git and `delay-analysis-log.md`.

- Verify fixture integrity with `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` (expected `SHA256SUMS` SHA-256: `7da4af031f786b573974411ac9378dd773ba96b76e05b41a7dd0998734be5ff8`).

- Never force a language, package, or inference algorithm on the user.
