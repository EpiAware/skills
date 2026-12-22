# `DistributionsInference.jl`

<!-- generated:start -->
The inference layer for the EpiAware composable-modelling stack.

- Docs: `https://distributionsinference.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/DistributionsInference.jl` (MIT licence).
- Registered version: `0.1.0`. Check yours with `Pkg.status("DistributionsInference")`, and look names up with `@doc` and `names(DistributionsInference)`.
- Extensions load with `using Bijectors`, `using ComposedDistributions`, `using DynamicPPL`, `using DynamicPPL, FlexiChains`, `using FlexiChains`, `using Mooncake` or `using Optim`.
<!-- generated:end -->

## When to Use It

Use `DistributionsInference.jl` to bridge EpiAware distributions to DynamicPPL and Turing models, bijector codecs, and optimisation objectives.
Use the individual distribution packages to construct densities and `ComposableTuringIDModels.jl` for full epidemic models.

## Gotchas

- `DistributionsInference.jl` exports nothing and declares its API via Julia `public` bindings, so always qualify calls as `DistributionsInference.<name>`.
- PPL, bijector, optimiser, and codec methods live in the extensions listed above, and stay unavailable until those packages are loaded.
- Inspect public names via `names(DistributionsInference; all = false)` and `@doc DistributionsInference.<name>` after loading extension triggers.
