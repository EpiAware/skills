# Stage 3: Model Specification, Validation, and Criticism

Grounded in Section 3.9 of [Abbott et al. (2026)](https://github.com/seabbs/a-workflow-for-infectious-disease-modelling) and [Gelman et al. (2020)](https://arxiv.org/abs/2011.01808).
Apply every step below to each single-source submodel independently before attempting joint data integration.

## Entry Gate

Verify that `workflow-log.md` records completed Stage 1 modular DAGs and Stage 2 inference and diagnostic plans.

## Steps

1. **Choose the model family per module**.
   Treat model family selection (deterministic or stochastic compartmental ODE/PDE, discrete-time renewal or branching process, agent-based, or hybrid such as ODE process plus discrete-time statistical observation) as part of prior specification.
   Revisit Stage 1 DAG complexity or Stage 2 inference choices if the chosen family shifts likelihood tractability.
2. **Specify priors and run visual prior predictive checks**.
   Use domain-informed priors (widened appropriately across pathogens) or weakly informative regularising priors; avoid flat uniform priors in multi-parameter models.
   Simulate synthetic trajectories from the prior before viewing real data and inspect visual prior predictive overlays ([Gabry et al. 2019](https://doi.org/10.1111/rssa.12378)) to verify realistic epidemic scales and catch prior-data conflict early.
3. **Validate computation before fitting real data**.
   Test parameter recovery on known synthetic scenarios ([Bouman et al. 2024](https://doi.org/10.1371/journal.pcbi.1011575)).
   Delegate single-domain submodels to their canonical verification fixtures in `linelist-data-audit`, `delay-distribution`, `transmission-pairs`, `nowcasting`, `growth-rate-estimation`, `rt-estimation`, `severity-estimation`, `epidemic-forecasting`, or `forecast-evaluation`.
   For newly composed joint submodels, run simulation-based calibration (SBC) rank checks ([Talts et al. 2018](https://arxiv.org/abs/1804.06788)) to verify unbiased posterior computation across prior draws.
   Diagnose poor mixing via non-centred reparameterisation, submodel inspection, or multi-chain multimodality checks before touching real outbreak data.
4. **Critique fitted models via predictive checks, identifiability, and conflict detection**.
   Run visual posterior- and mixed-predictive checks ([Gabry et al. 2019](https://doi.org/10.1111/rssa.12378)) alongside time-aware cross-validation to avoid double-use overconfidence.
   Assess parameter identifiability and decide explicitly whether any non-identifiable nuisance parameter affects the target estimand when uncertainty is propagated properly.
   Check prior sensitivity and probe for prior-data conflict, between-source conflict, or within-source conflict before trusting parameter estimates.
   Summarise prior-to-posterior shifts in units of prior IQRs so prior-data conflict and weakly informed parameters are comparable across scales.
   Plot divergent transitions directly in parameter space (pair or parallel-coordinate plots) to locate funnels, boundary ridges, or geometry bottlenecks.
5. **Compare candidate models and check intended-use performance**.
   Compare candidate specifications with time-aware LOO-CV (inspecting Pareto-$k$ influential points), WAIC, visual PPCs, and out-of-sample proper scoring rules on both natural and log scales (delegate formal scoring to `forecast-evaluation`).
   Aim to maximise sharpness subject to calibration, and validate performance at the exact forecast horizon or counterfactual setting required by stakeholders.
   For counterfactual scenarios, propagate joint posterior draws and keep unaffected random events matched across scenarios.

## Exit Gate

Append `## Stage 3` to `workflow-log.md` with model family, priors, visual prior/posterior predictive checks, synthetic recovery or SBC status, conflict findings, and candidate model comparison.
Proceed to [04-integration-and-iteration.md](04-integration-and-iteration.md).
