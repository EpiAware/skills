# `ConvolvedDistributions.jl`

- Stable docs: `https://convolveddistributions.epiaware.org/stable/` (`getting-started/` and `llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ConvolvedDistributions.jl` (MIT licence).

## Package Boundary

Use `ConvolvedDistributions.jl` for sums and convolutions of independent continuous or discrete distributions (for example incubation plus onset-to-report).
Use `CensoredDistributions.jl` for observation censoring or truncation and `ComposedDistributions.jl` for multi-branch event graphs.

## Gotchas and Extension Triggers

- Compose `ConvolvedDistributions.jl` with `CensoredDistributions.jl` when a summed delay is also censored or truncated.
- Numerical quadrature, optimisation, and AD extensions activate only after loading trigger packages (`using Integrals`, `using Optimization`, `using OptimizationOptimJL`, `using Enzyme`, `using Mooncake`, or `using ChainRulesCore`).

## Live Lookup

Check the installed version with `Pkg.status("ConvolvedDistributions")`.
Inspect live convolution constructors and numerical backends via `@doc` and `names(ConvolvedDistributions)`.
