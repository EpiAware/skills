# [Growth-Rate Estimation](@id skill-growth-rate-estimation)

The `growth-rate-estimation` skill guides time-varying epidemic growth-rate estimation `r(t)`, doubling or halving times, and discrete Wallinga and Lipsitch `r(t)`-to-`R(t)` conversion in any language or smoothing method.
It provides a generation-interval-free summary of epidemic speed alongside calibrated negative-binomial smoothing, right-truncation adjustments, and verified discrete moment-generating-function conversion.

## Methodological Grounding

The workflow draws on Wallinga and Lipsitch (2007, *Proc R Soc B* 274:599–604), Parag, Thompson, and Donnelly (2022, *JRSS A* 185:S5–S15), and Pellis et al. (2022, *JRSS A* 185:S110–S130).
It also follows Park et al. (2019, *Epidemics* 29:100353) and Gostic et al. (2020, *PLOS Comput Biol* 16(12):e1008409) on generation-interval versus serial-interval conversion bias.

- **Stage 1 (Scope and data audit)** confirms the time axis, overdispersion, right-truncation completeness, and whether upstream generation intervals are needed.
- **Stage 2 (Specification and scaling)** specifies latent growth-rate dynamics, NB2 count likelihoods, multiplicative completeness adjustments, and exact 1-indexed discrete Wallinga and Lipsitch conversion.
- **Stage 3 (Canonical verification)** checks deterministic MGF, doubling-time, and NB2 operators (Tier 1) and recovers growth rates and conversions across fixtures `G1`–`G3` (Tier 2).
- **Stage 4 (Fitting and criticism)** audits prior predictive behaviour, convergence, lag-1 and lag-7 residuals, right-edge completeness sensitivity, and conversion validity near turning points.
- **Stage 5 (Reporting and handoff)** reports `r(t)` and `P(r(t) > 0)` cleanly, suppresses doubling-time intervals spanning zero, and exports handoff tables for `rt-estimation` and `forecast-evaluation`.

## Key Pitfalls Guarded

- Estimating `r(t)` from noisy raw daily log ratios or naive rolling log-linear windows with arbitrary offsets.
- Fitting Poisson smoothers to overdispersed surveillance counts and understating uncertainty on `r(t)`.
- Misinterpreting real-time right-truncation dips as epidemic decline or dividing raw counts by completeness `y / F`.
- Reporting broken doubling-time intervals across `+-Inf` when the 95% interval for `r(t)` spans zero.
- Substituting wider-variance serial intervals, moment-matched continuous Gamma formulas on non-Gamma generation intervals, or lag-0 shifted PMFs in Wallinga and Lipsitch conversion.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for implementation or an optional cross-check, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
