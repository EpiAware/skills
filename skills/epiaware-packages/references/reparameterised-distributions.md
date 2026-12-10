# `ReparameterisedDistributions.jl`

- Stable docs: `https://reparameteriseddistributions.epiaware.org/stable/` (`getting-started/` and `llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ReparameterisedDistributions.jl` (MIT licence).

## Package Boundary

Use `ReparameterisedDistributions.jl` to switch parameterisations of `Distributions.jl` families (for example mean and standard deviation versus shape and scale).
Use `ModifiedDistributions.jl` for structural transforms and `CensoredDistributions.jl` for observation censoring.

## Gotchas and Extension Triggers

- Parameter conversion helpers live in this dedicated package rather than inside censoring or inference packages.
- Root-finding and AD extensions activate only after loading trigger packages (`using Roots`, `using ForwardDiff`, `using Enzyme`, or `using Mooncake`).

## Live Lookup

Check the installed version with `Pkg.status("ReparameterisedDistributions")`.
Inspect available parameterisation wrappers via `@doc` and `names(ReparameterisedDistributions)`.
