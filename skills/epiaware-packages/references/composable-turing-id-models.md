# `ComposableTuringIDModels.jl`

<!-- generated:start -->
A toolkit for composable probabilistic infectious disease modelling in Julia.

- Docs: `https://composableturingidmodels.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ComposableTuringIDModels.jl` (Apache-2.0 licence).
- Registered version: `0.1.2`; check yours with `Pkg.status("ComposableTuringIDModels")`, and look names up with `@doc` and `names(ComposableTuringIDModels)`.
- Extensions load with `using Catalyst, ModelingToolkit` or `using Enzyme`.
<!-- generated:end -->

## When to Use It

For a Bayesian epidemic model in Turing, built from parts for transmission, infections, and the data.
Use `ReproductionNumber.jl` for a quick estimate and `DistributionsInference.jl` to fit a single delay.

## Gotchas

- Written for `0.2`, not released when this card was written.
- `R_to_r`, `r_to_R`, and `expected_Rt` are in `ReproductionNumber.jl`, as `growth_rate` and `reproduction_number`.
- `HalfNormal(μ)` is `truncated(Normal(0, σ); lower = 0)` with `σ` about `1.25μ`, because `μ` was the mean.
- Delays take `max_delay` and `width` in place of `D` and `Δd`; `D = 15` stopped at day 14, and `max_delay = 15` includes day 15.
- `AR`, `MA`, `RandomWalk`, and `arima` come from `ComposableTimeSeries.jl`: write `LatentSeries(RandomWalk())`.
- The parameters of an estimated delay are `delay.param1` and `delay.param2` in a chain, where `0.1.2` had `delay.θ`; wrap the inner of two estimated delays in `PrefixObservationModel`.
- Common names such as `Renewal` are no longer exported, so import them by name.
- `forecast(rng, model, y, chain, 7)` takes the random numbers first; it is an error for Gaussian processes and `ConcatLatentModels`, where earlier versions could return wrong forecasts.
- Some results change without an error, so refit models with a day-of-week effect and a delay, a total whose window starts before the first observation, or a series differenced twice.
- Julia `1.12` is the minimum.
- Check in the tutorials what data a model needs, and how many earlier days.
- The licence is Apache-2.0, where most of these packages use MIT.
