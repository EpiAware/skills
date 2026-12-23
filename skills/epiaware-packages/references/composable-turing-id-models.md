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

- Written for `0.2`, not released when this card was written; Julia `1.12` is the minimum.
- Turing is no longer installed with it: use `Pkg.add(["ComposableTuringIDModels", "Turing"])`, then `using Turing`.
- `R_to_r`, `r_to_R`, and `expected_Rt` are in `ReproductionNumber.jl`, as `growth_rate` and `reproduction_number`.
- `HalfNormal(μ)` is `truncated(Normal(0, σ); lower = 0)` with `σ` about `1.25μ`, because `μ` was the mean.
- Delays take `max_delay` and `width` in place of `D` and `Δd`; `D = 15` stopped at day 14, and `max_delay = 15` includes day 15.
- `AR`, `MA`, `RandomWalk`, and `arima` come from `ComposableTimeSeries.jl`: write `LatentSeries(RandomWalk())`.
- In a chain, `delay.θ` is now `delay.param1`, `delay.param2`, and `gen.θ` is `generation_time.param1`, `generation_time.param2`; wrap the inner of two estimated delays in `PrefixObservationModel`.
- `gen_int` is now `generation_time`, as in `pairwise_generation_time`.
- Common names such as `Renewal` are no longer exported, so import them by name.
- `forecast(rng, model, y, chain, 7)` takes the random numbers first; it is an error for Gaussian processes and `ConcatLatentModels`, where earlier versions could return wrong forecasts.
- Some results change without an error, so refit models with a day-of-week effect and a delay, a total whose window starts before the first observation, or a series differenced twice.
- Check in the tutorials what data a model needs, and how many earlier days.
