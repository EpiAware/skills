# `ComposableRecurrences.jl`

- Live docs: `https://composablerecurrences.epiaware.org/dev/` (`tutorials/` and `llms.txt` when published; `stable/` is not yet deployed).
- GitHub: `https://github.com/EpiAware/ComposableRecurrences.jl` (MIT licence).

## Package Boundary

Use `ComposableRecurrences.jl` for discrete-time renewal recurrences, delay convolutions, depletion, and time-varying operators across single or multiple strata.
Use `CensoredDistributions.jl` for linelist delay estimation and `ComposableTuringIDModels.jl` for full Bayesian Turing models.

## Gotchas and Extension Triggers

- Generation-interval recurrences are lag-1-first (zero day-0 mass) while observation convolutions are lag-0-first.
- Distribution, FFT, GPU, Reactant, and AD extensions activate only after loading trigger packages (`using CensoredDistributions`, `using Distributions`, `using FFTW`, `using Enzyme`, `using Mooncake`, or `using Reactant`).

## Live Lookup

Check the installed version with `Pkg.status("ComposableRecurrences")`.
Read the `tutorials/` section and inspect live operators with `@doc` and `names(ComposableRecurrences)`.
