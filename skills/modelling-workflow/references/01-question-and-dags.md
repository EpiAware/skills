# Stage 1: Research Question, Data Review, and Model DAGs

Grounded in Sections 2 and 3.1–3.6 of [Abbott et al. (2026)](https://github.com/seabbs/a-workflow-for-infectious-disease-modelling).

## Entry Gate

Create `workflow-log.md` in the user's project before drafting equations or code.
Check [skill-routing-and-handoffs.md](skill-routing-and-handoffs.md) if a single standalone domain skill already covers the user's request.

## Steps

1. **Define the research question, target estimands, and explicit scope**.
   Translate public-health decisions into explicit target parameters $\theta$ (for example $R_t$, severity ratios, short-term forecasts, or offspring dispersion $k$).
   State what the analysis cannot answer (for example aggregate case counts cannot identify transmission trees, and national $R_t$ hides local heterogeneity).
2. **Develop the latent process DAG in state-space form**.
   Separate latent epidemic states $X_t$ evolving via $p(X_t \mid X_{t-1}, \theta)$ from observed streams $Y_t$ generated via $p(Y_t \mid X_t, \theta)$.
   Start with a parsimonious core transmission representation (such as a renewal or compartmental process) and add strata, immunity, or contact structure only as justified ([Bouman et al. 2024](https://doi.org/10.1371/journal.pcbi.1011575)).
   Keep biological transmission mechanisms in the process DAG and measurement steps in the observation DAG (for example wastewater shedding sits in the observation DAG unless environmental shedding causes infection).
3. **Characterise and select data sources systematically**.
   Review each candidate surveillance stream across six core characteristics before committing to it:
   - **Metadata**: study design and primary clinical or surveillance purpose.
   - **Scope**: target population, stratification, and routine versus triggered collection.
   - **Resolution**: individual versus aggregated format, temporal frequency, and spatial granularity.
   - **Data quality**: completeness, delays, measurement noise, and ascertainment biases.
   - **Data utility**: direct versus indirect information on target estimands.
   - **Practical considerations**: scalability, record linkage potential, latency, and access constraints.
   Start with the minimum data streams required for the estimands and prioritise complementary signals over redundant complexity.
4. **Construct one observation DAG per data stream**.
   Trace every step from latent infection to recorded datum (healthcare seeking, testing, laboratory reporting, or sewage transport and PCR quantification).
   Include ascertainment probabilities, reporting delays, missingness mechanisms, overdispersion, and inter-stream dependencies where individuals appear in multiple systems.
5. **Refine and modularise into independently verifiable submodels**.
   Align process complexity with data support; never treat fixed parameters casually because fixed values act as infinitely strong priors.
   Decompose the joint DAG into single-source submodels (process DAG plus one observation DAG, or process and observation separately when complex) so each module is validated before integration.
   If domain knowledge supports multiple plausible DAGs, carry each candidate through validation for formal comparison.

## Exit Gate

Append `## Stage 1` to `workflow-log.md` with target estimands, six-part data review summary, process and observation DAGs, and the list of modular submodels.
Proceed to [02-inference-and-implementation.md](02-inference-and-implementation.md).
