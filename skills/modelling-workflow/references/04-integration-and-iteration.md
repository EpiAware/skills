# Stage 4: Data Integration, Workflow Iteration, and Reporting

Grounded in Sections 3.10 and 4.1–4.2 (Figure 4) of [Abbott et al. (2026)](https://github.com/seabbs/a-workflow-for-infectious-disease-modelling).

## Entry Gate

Verify that `workflow-log.md` records validated single-source submodels from Stage 3 with resolved convergence and predictive-check issues.
Read [skill-routing-and-handoffs.md](skill-routing-and-handoffs.md) to guard cross-skill boundaries before combining modules.
If using EpiAware Julia packages for joint implementation or cross-checks, load `epiaware-packages` (or [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Steps

1. **Compare single-source submodels before integrating**.
   Inspect latent trajectories ($I_t$, $R_t$) inferred independently from each stream to detect conflicts early.
   A constant timing lag between streams points to misspecified delays or shedding profiles (loop back to Stage 3); a transient divergence in one stream points to time-varying ascertainment or observation bias (loop back to Stage 1).
   Draw per-stream data-cutoff vertical rules on multi-stream trajectory plots to separate each stream's fitted observation span from any un-anchored projection beyond its cutoff.
2. **Choose the integration strategy via the decision tree**.
   Combine validated modules sequentially, re-running Stages 2 and 3 after each added stream:
   - **Full joint modelling**: preferred when streams share latent states or have complex dependencies, preserving conflict diagnostics and coherent uncertainty.
   - **Markov melding or normal stage-2 approximation**: use when combining pre-fitted submodels into a joint posterior efficiently; a stage-1 summary $\hat{y}_1 \sim \mathcal{N}(\theta, \hat{\sigma}_1^2)$ on an appropriate scale approximates product-of-experts melding when full melding is unavailable.
   - **Cut posteriors**: restrict feedback from a less trusted module into a more trusted module when misspecification cannot yet be resolved.
   - **Ensembling independent models**: use Bayesian stacking, model averaging, or meta-analytic pooling only when compute, data access, or team boundaries block joint modelling.
     Enforce identical target estimands, aligned temporal definitions, and downweighting when component models share overlapping data, noting that output ensembling discards conflict diagnostics.
3. **Manage outbreak evolution through modular iteration**.
   Schedule regular review points (more frequent during acute outbreak phases) to check two iteration triggers:
   - New biological knowledge or surveillance streams emerge (for example wastewater, serology, or transmission pairs).
   - Policy priorities shift from early characterisation toward intervention evaluation or long-term planning.
   Update only the affected process or observation DAG modules while preserving validated components.
4. **Report decisions, artefacts, and limitations transparently**.
   Document stage-by-stage rationales for data selection, DAG assumptions, integration choices, validation checks, and unresolved limitations.
   Publish analysis code, mathematical specifications, visual DAG schematics, and synthetic validation examples alongside results even when confidential raw data cannot be shared.

## Exit Gate

Append `## Stage 4` to `workflow-log.md` with single-source conflict comparison, integration choice and validation results, iteration review cadence, and transparent reporting artefacts.
