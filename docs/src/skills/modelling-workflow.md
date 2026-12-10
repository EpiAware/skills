# [Modelling Workflow](@id skill-modelling-workflow)

The `modelling-workflow` skill orchestrates end-to-end compositional infectious disease modelling across multiple surveillance data streams.
It adapts Abbott et al. (2026) into an iterative four-stage workflow that delegates domain modelling to standalone skills without duplicating their internal stages.

## Methodological Grounding

The workflow combines state-space process and observation DAG separation (Abbott et al. 2026) with Bayesian workflow criticism (Gelman et al. 2020; Gabry et al. 2019), simulation-based calibration (Talts et al. 2018), and epidemiological workflow validation (Bouman et al. 2024).

- **Stage 1 (Question, data review, and DAGs)** defines target estimands and scope, reviews streams across six core characteristics, builds separate process and observation DAGs, and modularises into single-source submodels.
- **Stage 2 (Inference and implementation)** assesses complexity and tractability, selects matched inference methods (HMC/NUTS, SMC/PMCMC, INLA, VI, or ABC), plans modular PPL code, and locks method-specific diagnostics.
- **Stage 3 (Specification and validation)** selects model families, runs visual prior predictive checks, verifies computation via synthetic recovery and SBC, probes identifiability and data-source conflict, and compares candidates.
- **Stage 4 (Integration, iteration, and reporting)** chooses between full joint modelling, Markov melding, cut posteriors, and ensembling, tracks outbreak-driven iteration, and publishes transparent code and limitations.

## Cross-Skill Routing and Case-Study Ladder

An on-demand routing reference maps subtasks to shipped skills (`delay-distribution`, `nowcasting`, `rt-estimation`, `forecast-evaluation`, `epiaware-packages`, `julia-workflow`) and guards against delay double-counting and point-estimate plug-ins.
It also summarises the paper's four-step case-study ladder from single-source cases through deaths, wastewater, and individual-level transmission pairs.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for implementation or cross-checks, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
