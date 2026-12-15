# Compositional Infectious Disease Modelling Workflow

> - **Skill**: `modelling-workflow`
>
> - **Description**: Guides end-to-end compositional infectious disease modelling grounded in Abbott et al. (2026), covering target estimands, process versus observation DAG modularisation, inference selection, validation, and multi-source data integration across skills. Use when designing a multi-component outbreak analysis or integrating multiple surveillance streams. Do not use for standalone delay estimation (use delay-distribution), standalone nowcasting (use nowcasting), standalone Rt estimation (use rt-estimation), or standalone forecast scoring (use forecast-evaluation).
>
> - **Licence**: MIT
>
> - **Source**: [`skills/modelling-workflow/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/modelling-workflow/SKILL.md)
>
>

This orchestrator adapts [Abbott et al. (2026)](https://github.com/seabbs/a-workflow-for-infectious-disease-modelling) into an iterative four-stage workflow across `workflow-log.md`. Read only one reference file at a time, and delegate domain tasks to specialised skills without duplicating their internal stages.

## Sequential Stages
- Stage 1 (start here): [references/01-question-and-dags.md](01-question-and-dags.md)

- Stage 2 (after Stage 1 DAGs and modules): [references/02-inference-and-implementation.md](02-inference-and-implementation.md)

- Stage 3 (after Stage 2 inference plan): [references/03-specification-and-validation.md](03-specification-and-validation.md)

- Stage 4 (after Stage 3 validated submodels): [references/04-integration-and-iteration.md](04-integration-and-iteration.md)

## On-Demand Routing Reference
- Shipped skill routing, double-counting hazards, and 4-step case-study ladder: [references/skill-routing-and-handoffs.md](skill-routing-and-handoffs.md) (read during Stages 1 and 4)

## Iteration Rule

Model development is rarely a single forward pass. When validation, identifiability, or integration exposes conflict or misspecification, loop back explicitly to the affected stage and record the revision in `workflow-log.md`. Never skip single-source submodel validation before fitting a joint multi-source model.
