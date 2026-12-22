# `ComposableRecurrences.jl`

<!-- generated:start -->
Composable and differentiable recurrences and convolutions in Julia.

- Docs: `https://composablerecurrences.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ComposableRecurrences.jl` (MIT licence).
- Registered version: `0.2.0`. Check yours with `Pkg.status("ComposableRecurrences")`, and look names up with `@doc` and `names(ComposableRecurrences)`.
- Extensions load with `using ADTypes, DifferentiationInterface`, `using ADTypes, Enzyme, EnzymeTestUtils`, `using ADTypes, Mooncake, Random`, `using Adapt, KernelAbstractions`, `using Adapt, KernelAbstractions, Reactant`, `using CensoredDistributions, Distributions`, `using Distributions`, `using Enzyme`, `using FFTW`, `using Functors`, `using GPUArrays, KernelAbstractions`, `using LogExpFunctions` or `using Reactant`.
<!-- generated:end -->

## When to Use It

Use `ComposableRecurrences.jl` for discrete-time renewal recurrences, delay convolutions, depletion, and time-varying operators across single or multiple strata.
Use `CensoredDistributions.jl` for linelist delay estimation, `ComposableTuringIDModels.jl` for Turing models, or [Wren.jl](https://juliabayes.org/Wren.jl/) alongside `Turing.jl` for probabilistic programming.

## Gotchas

- Generation-interval recurrences are lag-1-first (zero day-0 mass) while observation convolutions are lag-0-first.
- Distribution, FFT, GPU, Reactant, and AD support come from the extensions listed above, and activate only once those packages are loaded.

## Tutorials and FAQ

- [Master FAQ and feature lookup](https://composablerecurrences.epiaware.org/dev/how-to/faq.html) (including `growth`, `growth_gain`, and `exponential_history`).
- Delays and reporting: [nowcasting](https://composablerecurrences.epiaware.org/dev/tutorials/delays-and-reporting/nowcasting.html), [time-varying delays](https://composablerecurrences.epiaware.org/dev/tutorials/delays-and-reporting/time-varying-delays.html), [clinical outcomes](https://composablerecurrences.epiaware.org/dev/tutorials/delays-and-reporting/clinical-outcomes.html), and [three-towns forward](https://composablerecurrences.epiaware.org/dev/tutorials/delays-and-reporting/three-towns-forward.html); transmission: [renewal then delay](https://composablerecurrences.epiaware.org/dev/tutorials/transmission/renewal-then-delay.html), [latent processes](https://composablerecurrences.epiaware.org/dev/tutorials/transmission/latent-processes.html), [reproduction number](https://composablerecurrences.epiaware.org/dev/tutorials/transmission/reproduction-number.html), and [imported cases](https://composablerecurrences.epiaware.org/dev/tutorials/transmission/imported-cases.html); fitting and forecasting: [conjugate `R_t`](https://composablerecurrences.epiaware.org/dev/tutorials/forecasting-and-fitting/conjugate-reproduction-number.html), [overdispersed `R_t`](https://composablerecurrences.epiaware.org/dev/tutorials/forecasting-and-fitting/overdispersed-reproduction-number.html), and [state-continuation forecasting](https://composablerecurrences.epiaware.org/dev/tutorials/forecasting-and-fitting/forecasting.html).
