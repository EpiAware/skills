# `LoweredDistributions.jl`

- Stable docs: `https://lowereddistributions.epiaware.org/stable/` (`getting-started/` and `llms.txt` when published).
- GitHub: `https://github.com/EpiAware/LoweredDistributions.jl` (MIT licence).

## Package Boundary

Use `LoweredDistributions.jl` to lower dwell-time and event-graph distributions into phase-type, CTMC, ODE, Petri-net, or jump-process representations.
Use `ComposedDistributions.jl` to define the event graph and `ComposableRecurrences.jl` for discrete-time renewal recurrences.

## Gotchas and Extension Triggers

- Lowering targets depend on optional weakdep extensions that stay inactive until loaded.
- Load the relevant target packages (`using Catalyst`, `using JumpProcesses`, `using AlgebraicPetri`, `using SciMLBase`, `using ComposedDistributions`, or `using ConvolvedDistributions`) before calling backend-specific lowering methods.

## Next Release (`dev` Branch)

- `absorption_probability(m::CTMC, outcome, t; from)` gives the probability of absorption in `outcome` by time `t`, or in the long run when `t` is omitted.
- **Breaking:** Julia `1.12` is the minimum.

## Live Lookup

Check the installed version with `Pkg.status("LoweredDistributions")`.
Inspect live lowering methods via `@doc` and `names(LoweredDistributions)` after loading target extensions.
