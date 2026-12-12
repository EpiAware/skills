# `ComposableTuringIDModels.jl`
- Stable docs: `https://composableturingidmodels.epiaware.org/stable/` (`getting-started/`, `tutorials/`, and `llms.txt` when published).

- GitHub: `https://github.com/EpiAware/ComposableTuringIDModels.jl` (Apache-2.0 licence).

## Package Boundary

Use `ComposableTuringIDModels.jl` to assemble Bayesian infectious disease models in Turing from latent infection processes, observation models, and `ComposableRecurrences.jl` operators. Use `ComposableRecurrences.jl` for standalone deterministic operators and `DistributionsInference.jl` for standalone distribution fitting.

## Gotchas and Extension Triggers
- Check licence compatibility because this package uses Apache-2.0 rather than MIT.

- Check model data-requirement and observation lead-in contracts in the live tutorials before sampling.

- Symbolic ODE and Enzyme extensions activate only after loading trigger packages (`using Catalyst`, `using ModelingToolkit`, or `using Enzyme`).

## Live Lookup

Check the installed version with `Pkg.status("ComposableTuringIDModels")`. Read the `tutorials/` section and inspect model components via `@doc` and `names(ComposableTuringIDModels)`.
