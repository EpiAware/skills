# `ConvolvedDistributions.jl`
- Stable docs: `https://convolveddistributions.epiaware.org/stable/` (`getting-started/` and `llms.txt` when published).

- GitHub: `https://github.com/EpiAware/ConvolvedDistributions.jl` (MIT licence).

## Package Boundary

Use `ConvolvedDistributions.jl` for sums and convolutions of independent continuous or discrete distributions (for example incubation plus onset-to-report). Use `CensoredDistributions.jl` for observation censoring or truncation and `ComposedDistributions.jl` for multi-branch event graphs.

## Gotchas and Extension Triggers
- Compose `ConvolvedDistributions.jl` with `CensoredDistributions.jl` when a summed delay is also censored or truncated.

- Numerical quadrature, optimisation, and AD extensions activate only after loading trigger packages (`using Integrals`, `using Optimization`, `using OptimizationOptimJL`, `using Enzyme`, `using Mooncake`, or `using ChainRulesCore`).

## Next Release (`dev` Branch)
- `ConvolvedDistributions.occurrence_probability(d)` (public, not exported) owns the defective-law convention `cdf(d, Inf) == p`, and every `cdf` route saturates at `p`.

- The Fourier characteristic function of leaves without a closed form now integrates the outer tails, fixing mass lost in nested convolutions.

- **Breaking:** version `0.5` removes `convolve_series` and `delay_masses` (time-series convolution moves to `ComposableRecurrences.jl`) and needs Julia `1.12`.

- In progress, not yet merged: `mixed(Family, law)` will return a generic `Mixed{F, D}`.

## Live Lookup

Check the installed version with `Pkg.status("ConvolvedDistributions")` and inspect live constructors via `@doc` and `names(ConvolvedDistributions)`.
