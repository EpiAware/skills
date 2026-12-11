# Stage 4: Data Integration, Workflow Iteration, and Reporting

Prerequisite: validated single-source submodels from `## Stage 3` in `workflow-log.md` with resolved convergence and predictive-check issues.
Grounded in Sections 3.10 and 4.1–4.2 (Figure 4) of [Abbott et al. (2026)](https://github.com/seabbs/a-workflow-for-infectious-disease-modelling).
Read [skill-routing-and-handoffs.md](skill-routing-and-handoffs.md) to guard cross-skill boundaries before combining modules.

## Steps

1. **Compare single-source submodels before integrating**.
   Inspect latent trajectories ($I_t$, $R_t$) inferred independently from each stream to detect conflicts early.
   A constant timing lag between streams points to misspecified delays or shedding profiles, so loop back to Stage 3.
   A transient divergence in one stream points to time-varying ascertainment or observation bias, so loop back to Stage 1.
   Draw per-stream data-cutoff vertical rules on multi-stream trajectory plots to separate each stream's fitted observation span from any un-anchored projection beyond its cutoff.
2. **Choose the integration strategy via the decision tree**.
   Combine validated modules sequentially, re-running Stages 2 and 3 after each added stream:
   - **Full joint modelling**: preferred when streams share latent states or have complex dependencies, preserving conflict diagnostics and coherent uncertainty.
   - **Markov melding or normal stage-2 approximation**: combine pre-fitted submodels into a joint posterior efficiently.
     A stage-1 summary $\hat{y}_1 \sim \mathcal{N}(\theta, \hat{\sigma}_1^2)$ on an appropriate scale approximates product-of-experts melding when full melding is unavailable.
   - **Cut posteriors**: restrict feedback from a less trusted module into a more trusted module when misspecification cannot yet be resolved.
   - **Ensembling independent models**: use Bayesian stacking, model averaging, or meta-analytic pooling only when compute, data access, or team boundaries block joint modelling.
     Enforce identical target estimands, aligned temporal definitions, and downweighting when component models share overlapping data, noting that output ensembling discards conflict diagnostics.
3. **Manage outbreak evolution through modular iteration**.
   Schedule regular review points (more frequent during acute outbreak phases) to check whether new biological knowledge or surveillance streams emerge, or whether policy priorities shift from early characterisation toward intervention evaluation or long-term planning.
   Update only the affected process or observation DAG modules while preserving validated components.
4. **Report decisions, artefacts, and limitations transparently**.
   Document stage-by-stage rationales for data selection, DAG assumptions, integration choices, validation checks, and unresolved limitations.
   Publish analysis code, mathematical specifications, visual DAG schematics, and synthetic validation examples alongside results even when confidential raw data cannot be shared.

Log `## Stage 4` in `workflow-log.md` with single-source conflict comparison, integration choice and validation results, iteration review cadence, and transparent reporting artefacts.
