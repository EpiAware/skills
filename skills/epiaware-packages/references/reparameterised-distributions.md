# `ReparameterisedDistributions.jl`

<!-- generated:start -->
Parameter-convention switches for Distributions.jl.

- Docs: `https://reparameteriseddistributions.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ReparameterisedDistributions.jl` (MIT licence).
- Registered version: `0.3.0`; check yours with `Pkg.status("ReparameterisedDistributions")`, and look names up with `@doc` and `names(ReparameterisedDistributions)`.
- Extensions load with `using Enzyme`, `using ForwardDiff`, `using Mooncake`, `using Roots` or `using Test`.
<!-- generated:end -->

## When to Use It

Use `ReparameterisedDistributions.jl` to switch parameterisations of `Distributions.jl` families (for example mean and standard deviation versus shape and scale).
Use `ModifiedDistributions.jl` for structural transforms and `CensoredDistributions.jl` for observation censoring.

## Gotchas

- Root-finding and AD support come from the extensions listed above, and activate only once those packages are loaded.
