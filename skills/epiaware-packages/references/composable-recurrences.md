# `ComposableRecurrences.jl`

<!-- generated:start -->
Composable and differentiable recurrences and convolutions in Julia.

- Docs: `https://composablerecurrences.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ComposableRecurrences.jl` (MIT licence).
- Registered version: `0.2.0`; check yours with `Pkg.status("ComposableRecurrences")`, and look names up with `@doc` and `names(ComposableRecurrences)`.
- Extensions load with `using ADTypes, DifferentiationInterface`, `using ADTypes, Enzyme, EnzymeTestUtils`, `using ADTypes, Mooncake, Random`, `using Adapt, KernelAbstractions`, `using Adapt, KernelAbstractions, Reactant`, `using CensoredDistributions, Distributions`, `using Distributions`, `using Enzyme`, `using FFTW`, `using Functors`, `using GPUArrays, KernelAbstractions`, `using LogExpFunctions` or `using Reactant`.
<!-- generated:end -->

## When to Use It

For the two daily sums most epidemic models need: infections from past infections, and reports from infections.
Use `ReproductionNumber.jl` to estimate a reproduction number and `CensoredDistributions.jl` to estimate the delay.

- `Recurrence(gt; lags)` is the renewal model and `Convolution(d; lags)` the delay; both act on a series, and `'` gives the reverse sum.
- `ComposableRecurrences.delay_lags(d; max_delay)` gives the number of lags to keep; days 0 to 30 are 31 lags.
- `TimeVarying`, `PerStratum`, and `Pairwise` let the delay or mixing change; `ComposableRecurrences.Depletion` uses up a population.
- See [count examples](examples-counts.md), the [FAQ](https://composablerecurrences.epiaware.org/dev/how-to/faq.html), [nowcasting](https://composablerecurrences.epiaware.org/dev/tutorials/delays-and-reporting/nowcasting.html), and [forecasting](https://composablerecurrences.epiaware.org/dev/tutorials/forecasting-and-fitting/forecasting.html).

## Gotchas

- Written for `0.3`; Julia `1.12` is the minimum, and passing a distribution needs `using Distributions`.
- In `0.2.0`, Mooncake and Enzyme reverse could give a wrong gradient without an error for a loss that uses the pressure from `record = ComposableRecurrences.Pressure()`, so rerun those fits.
- In `0.2.0`, Enzyme reverse can crash Julia when a loss carries a `State` round a loop, so make one call over all the times or use Mooncake.
- `Recurrence(d; lags)` with a delay now keeps same-day infections, which `0.2.0` dropped without a warning, so the same reproduction number gives more infections.
- `Recurrence(weights)` with a vector still starts at lag 1; add the lag 0 weight with `same_day`.
- A `Convolution` starts at lag 0; a `Recurrence` needs `history`, or infections to `add`, and is an error without either.
- A delay that can be negative is an error, so pass `truncated(d; lower = 0)`; do not censor a delay before passing it, because the package bins it by day.
