# [Delay Distributions](@id skill-delay-distribution)

The `delay-distribution` skill guides linelist delay estimation and reporting in any language or inference method.
It covers incubation periods, serial intervals, onset-to-hospitalisation, and onset-to-report delays.

## Methodological Grounding

The workflow follows Charniga et al. (2024, *PLOS Comput Biol* 20(10):e1012520, CC0) while shipping self-contained decision trees and checklists for offline use.

- **Stage 1 (Scope and data audit)** classifies primary and secondary events, ascertainment direction, and active biases using Charniga Fig 3 and Table 1.
- **Stage 2 (Specification and scaling)** separates latent delay families from double interval censoring, right truncation, right censoring, and primary tilting while checking scaling in cases `N` and strata `S`.
- **Stage 3 (Canonical verification)** isolates the core delay module and verifies it against static fixtures `C1`–`C4` (plus optional `F1e` and `F5`).
- **Stage 4 (Fitting and criticism)** checks convergence, real-`N` prior sensitivity, observed-scale visual posterior-predictive checks, and multi-family comparison.
- **Stage 5 (Reporting and handoff)** fills an honest `✅/🟡/❌` Charniga Tables 2 and 3 checklist, reports both truncation-adjusted and unadjusted estimates plus the full quantile grid, and exports downstream PMFs and draws.

## Key Pitfalls Guarded

- Treating single-date reporting as exact instead of doubly interval-censored.
- Applying midpoint `+0.5` offsets or clamping zero delays.
- Ordering secondary interval censoring before right truncation on partial final bins.
- Dropping right-censored cases in primary-ascertained cohorts.
- Combining forward right-truncation adjustment with backward dynamical growth weighting.
- Confusing data-closure date with analysis date when judging right truncation.
- Double-counting linelist and triangle delay information when handing off to `nowcasting`.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools, `references/epiaware-tools.md` signposts `CensoredDistributions.jl`, `ComposedDistributions.jl`, `ConvolvedDistributions.jl`, `ModifiedDistributions.jl`, `LoweredDistributions.jl`, `DistributionsInference.jl`, and `julia-workflow`.
