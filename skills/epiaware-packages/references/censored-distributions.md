# `CensoredDistributions.jl`

- Stable docs: `https://censoreddistributions.epiaware.org/stable/` (`getting-started/` and `llms.txt` when published).
- GitHub: `https://github.com/EpiAware/CensoredDistributions.jl` (MIT licence).

## Package Boundary

Use `CensoredDistributions.jl` for primary, secondary, and double interval censoring, right truncation, and right censoring of delay distributions.
Use `ConvolvedDistributions.jl` for sums of delays, `ModifiedDistributions.jl` for generic modifiers, and `DistributionsInference.jl` for fitting helpers.

## Gotchas and Extension Triggers

- EpiAware split the legacy `EpiAware.jl` monolith into composable packages, so never invent monolithic delay wrappers.
- Check operation ordering carefully (primary censoring, then truncation, then secondary interval censoring).
- Numerical quadrature, PPL, and AD extensions activate only after loading trigger packages (for example `using Integrals`, `using DynamicPPL`, `using Turing`, `using FlexiChains`, `using ChainRulesCore`, `using Enzyme`, or `using Mooncake`).

## Live Lookup

Check the installed version with `Pkg.status("CensoredDistributions")`.
Inspect current constructors and solvers via `@doc` and `names(CensoredDistributions)` after loading any needed extension trigger.
