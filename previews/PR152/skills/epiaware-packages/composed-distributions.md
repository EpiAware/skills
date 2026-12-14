# `ComposedDistributions.jl`
- Live docs: `https://composeddistributions.epiaware.org/dev/` (`getting-started/` and `llms.txt` when published; `stable/` is not yet deployed).

- GitHub: `https://github.com/EpiAware/ComposedDistributions.jl` (MIT licence).

## Package Boundary

Use `ComposedDistributions.jl` to build compositional event graphs combining multiple distributions in sequence, in parallel, or under competing risks. Use `ConvolvedDistributions.jl` for simple delay sums and `LoweredDistributions.jl` to lower composed graphs to ODE, CTMC, or jump representations.

## Gotchas and Extension Triggers
- Optimisation and Mooncake AD extensions activate only after loading trigger packages (`using Optimization`, `using OptimizationOptimJL`, or `using Mooncake`).

- Load `ComposedDistributions` alongside `DistributionsInference` for parameter codecs, and score right-truncated records with the reserved row field `obs_time`.

## Next Release (`dev` Branch)
- A `Compete` cause may be a defective law, so the race has `occurrence_probability` `1 - ∏(1 - p_k)` and `rand` returns `missing` times when no cause fires.

- Censored leaves (`primary_censored`, `interval_censored`, `double_interval_censored`) work inside a tree once `CensoredDistributions` is loaded; `censored` and `truncated` of a whole tree are still rejected.

- **Breaking:** leaf parameter names follow the family fields, so Gamma and Weibull use `:alpha, :theta`, Exponential `:theta`, and Uniform `:a, :b`; old chains cannot be read back.

- **Breaking:** Julia `1.12` is the minimum, and the Optimization extension, `convolve_series` methods, and underscore aliases are removed.

## Live Lookup

Check the installed version with `Pkg.status("ComposedDistributions")` and inspect live graph constructors via `@doc` and `names(ComposedDistributions)`.
