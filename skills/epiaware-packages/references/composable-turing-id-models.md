# `ComposableTuringIDModels.jl`

<!-- generated:start -->
A toolkit for composable probabilistic infectious disease modelling in Julia.

- Docs: `https://composableturingidmodels.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ComposableTuringIDModels.jl` (Apache-2.0 licence).
- Registered version: `0.1.2`. Check yours with `Pkg.status("ComposableTuringIDModels")`, and look names up with `@doc` and `names(ComposableTuringIDModels)`.
- Extensions load with `using Catalyst, ModelingToolkit` or `using Enzyme`.
<!-- generated:end -->

## When to Use It

Use `ComposableTuringIDModels.jl` to assemble Bayesian infectious disease models in Turing from latent infection processes, observation models, and `ComposableRecurrences.jl` operators.
Use `ComposableRecurrences.jl` for standalone deterministic operators and `DistributionsInference.jl` for standalone distribution fitting.

## Gotchas

- Check licence compatibility because this package uses Apache-2.0 rather than MIT.
- Check model data-requirement and observation lead-in contracts in the live tutorials before sampling.
- Symbolic ODE and Enzyme support come from the extensions listed above, and activate only once those packages are loaded.
- Read the `tutorials/` section of the docs before building a model.
