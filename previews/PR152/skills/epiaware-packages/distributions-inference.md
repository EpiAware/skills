# `DistributionsInference.jl`
- Stable docs: `https://distributionsinference.epiaware.org/stable/` (`getting-started/` and `llms.txt` when published).

- GitHub: `https://github.com/EpiAware/DistributionsInference.jl` (MIT licence).

## Package Boundary

Use `DistributionsInference.jl` to bridge EpiAware distributions to DynamicPPL and Turing models, bijector codecs, and optimisation objectives. Use the individual distribution packages to construct densities and `ComposableTuringIDModels.jl` for full epidemic models.

## Gotchas and Extension Triggers
- `DistributionsInference.jl` exports nothing and declares its API via Julia `public` bindings, so always qualify calls as `DistributionsInference.<name>`.

- PPL, bijector, optimiser, and codec methods live in weakdep extensions and stay unavailable until you load trigger packages (`using DynamicPPL`, `using Bijectors`, `using Optim`, `using AdvancedMH`, `using ComposedDistributions`, or `using ModifiedDistributions`).

## Next Release (`dev` Branch)
- `DistributionsInference.parameter_rows` is built in for Normal, LogNormal, Gamma, Weibull, Exponential, Beta, NegativeBinomial, Poisson, and Uniform, using the same parameter names as `ComposedDistributions.jl`.

- **Breaking:** the `DynamicPPLFlexiChainsExt` extension is renamed `DynamicPPLReadbackExt`, and Julia `1.12` is the minimum.

## Live Lookup

Check the installed version with `Pkg.status("DistributionsInference")`. Inspect public names via `names(DistributionsInference; all = false)` and `@doc DistributionsInference.<name>` after loading extension triggers.
