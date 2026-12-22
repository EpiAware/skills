# `LoweredDistributions.jl`

<!-- generated:start -->
A distribution-lowering hub: `lower` maps a `Distributions.Distribution` onto a backend-agnostic dynamical-systems representation.

- Docs: `https://lowereddistributions.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/LoweredDistributions.jl` (MIT licence).
- Registered version: `0.1.0`. Check yours with `Pkg.status("LoweredDistributions")`, and look names up with `@doc` and `names(LoweredDistributions)`.
- Extensions load with `using AlgebraicPetri`, `using Catalyst`, `using ComposedDistributions`, `using ConvolvedDistributions`, `using JumpProcesses` or `using SciMLBase`.
<!-- generated:end -->

## When to Use It

Use `LoweredDistributions.jl` to lower dwell-time and event-graph distributions into phase-type, CTMC, ODE, Petri-net, or jump-process representations.
Use `ComposedDistributions.jl` to define the event graph and `ComposableRecurrences.jl` for discrete-time renewal recurrences.

## Gotchas

- Lowering targets depend on the extensions listed above, so load the target package before calling its lowering methods.
