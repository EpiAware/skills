# `ComposableTimeSeries.jl`

<!-- generated:start -->
Build, fit and forecast time series models, such as ARIMA and exponential smoothing, from small blocks that also work inside a larger model.

- Docs: `https://composabletimeseries.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ComposableTimeSeries.jl` (MIT licence).
- Registered version: none yet, so this describes `main`. Check yours with `Pkg.status("ComposableTimeSeries")`, and look names up with `@doc` and `names(ComposableTimeSeries)`.
- Extensions load with `using Bijectors`, `using DistributionsInference`, `using EnzymeCore`, `using GPUArraysCore`, `using GeneralisedFilters`, `using KernelFunctions` or `using KernelFunctions, TemporalGPs`.
<!-- generated:end -->

## When to Use It

For forecasts from the counts alone, or for how a reproduction number or growth rate changes over time.
Use `ComposableRecurrences.jl` for infections and delays, and `ScoringRules.jl` to score forecasts.

- `ARIMA(p, d, q)`, `SARIMA`, `ETS`, and `LocalLevelModel` are ready made.
- `ComposableTimeSeries.chain` and `add` join blocks such as `AR`, `MA`, `Differencing`, `RandomWalk`, and `HSGP`.
- `parameter_space(model)` lists the values to give, and `model(values)` fixes them.
- `simulate(model, values, noise)` makes a series, `innovations(model, values, y)` recovers the noise, already multiplied by its standard deviation, and `forecast(model(values), y, noise)` carries it on.
- See [count examples](examples-counts.md) and [composing models](https://composabletimeseries.epiaware.org/dev/tutorials/composing-models.html).

## Gotchas

- Written for `0.1`, not registered when this card was written.
- The noise is an argument, so pass `randn(n)`; pass zeros for a path without noise.
- Only the ready-made models are exported, so import `forecast`, `simulate`, and the blocks by name.
- Fitting helpers load with `using DistributionsInference` or `using Bijectors`, and filters with `using GeneralisedFilters`.
