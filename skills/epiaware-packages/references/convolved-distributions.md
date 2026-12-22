# `ConvolvedDistributions.jl`

<!-- generated:start -->
Raw-distribution convolution and shared numeric quadrature for any `Distributions.jl` distribution.

- Docs: `https://convolveddistributions.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ConvolvedDistributions.jl` (MIT licence).
- Registered version: `0.4.2`; check yours with `Pkg.status("ConvolvedDistributions")`, and look names up with `@doc` and `names(ConvolvedDistributions)`.
- Extensions load with `using ChainRulesCore`, `using ChainRulesCore, Mooncake`, `using Enzyme`, `using Integrals` or `using Optimization, OptimizationOptimJL`.
<!-- generated:end -->

## When to Use It

Use `ConvolvedDistributions.jl` for sums and convolutions of independent continuous or discrete distributions (for example incubation plus onset-to-report).
Use `CensoredDistributions.jl` for observation censoring or truncation and `ComposedDistributions.jl` for multi-branch event graphs.

## Gotchas

- Compose `ConvolvedDistributions.jl` with `CensoredDistributions.jl` when a summed delay is also censored or truncated.
- Numerical quadrature, optimisation, and AD support come from the extensions listed above, and activate only once those packages are loaded.
