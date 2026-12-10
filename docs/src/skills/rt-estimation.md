# [Rt Estimation](@id skill-rt-estimation)

The `rt-estimation` skill guides time-varying reproduction number estimation from case, hospitalisation, or death counts in any language or smoothing method.
It treats infection-to-observation delays and real-time right truncation as central rather than optional extras.

## Methodological Grounding

The workflow builds on Gostic et al. (2020, *PLOS Comput Biol* 16(12):e1008409) and standardises how delay and nowcast handoffs enter renewal models.

- **Stage 1 (Scope and data audit)** establishes the shared infection-day and report-day time axis, generation-interval source, observation delays, and right-edge completeness.
- **Stage 2 (Specification and scaling)** separates latent renewal dynamics from delay convolution and overdispersion, checks scaling in time points `T`, lags `L`, and strata `S`, and declares generative or two-step tracks.
- **Stage 3 (Canonical verification)** checks deterministic renewal and convolution operators on off-truth trajectories (Tier 1) and recovers `R_t` trajectories across fixtures `R1`–`R4` (Tier 2).
- **Stage 4 (Fitting and criticism)** audits prior predictive behaviour, convergence, delay-uncertainty propagation, and observed-scale predictive checks.
- **Stage 5 (Reporting and handoff)** completes the Gostic checklist and hands off retrospective forecast trajectories to `forecast-evaluation`.

## Key Pitfalls Guarded

- Fitting renewal equations directly to report dates without infection-to-observation convolution.
- Shifting observed counts backward by the mean delay, blurring sharp transitions and dropping the recent tail.
- Allowing day-0 mass in the discrete generation interval (`g_0 > 0`).
- Hallucinating a right-edge `R_t` collapse from incomplete recent reporting or using a naive `y / F` plug-in.
- Using Poisson likelihoods on overdispersed counts or fitting `R_t` to a nowcast median point estimate.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for implementation or an optional cross-check, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
