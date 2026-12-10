# `ComposedDistributions.jl`

- Live docs: `https://composeddistributions.epiaware.org/dev/` (`getting-started/` and `llms.txt` when published; `stable/` is not yet deployed).
- GitHub: `https://github.com/EpiAware/ComposedDistributions.jl` (MIT licence).

## Package Boundary

Use `ComposedDistributions.jl` to build compositional event graphs combining multiple distributions in sequence, in parallel, or under competing risks.
Use `ConvolvedDistributions.jl` for simple delay sums and `LoweredDistributions.jl` to lower composed graphs to ODE, CTMC, or jump representations.

## Gotchas and Extension Triggers

- Compositional event graphs live here rather than in any legacy `EpiAware.jl` monolith.
- Optimisation and Mooncake AD extensions activate only after loading trigger packages (`using Optimization`, `using OptimizationOptimJL`, or `using Mooncake`).
- Load `ComposedDistributions` alongside `DistributionsInference` when using parameter codecs for composed graphs.

## Live Lookup

Check the installed version with `Pkg.status("ComposedDistributions")`.
Inspect live graph constructors and macro syntax via `@doc` and `names(ComposedDistributions)`.
