# `ComposedDistributions.jl`

<!-- generated:start -->
A verb grammar for n-ary composition over any `Distributions.jl` distribution.

- Docs: `https://composeddistributions.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ComposedDistributions.jl` (MIT licence).
- Registered version: `0.1.1`; check yours with `Pkg.status("ComposedDistributions")`, and look names up with `@doc` and `names(ComposedDistributions)`.
- Extensions load with `using Bijectors` or `using Mooncake`.
<!-- generated:end -->

## When to Use It

For pathways of several events, such as onset to admission to death or recovery, scored as one distribution.
Use `ConvolvedDistributions.jl` for a plain sum of delays and `LoweredDistributions.jl` to turn a pathway into a compartmental model.

- `sequential` puts events in order, `parallel` runs branches side by side, `resolve` splits by probability, and `compete` races causes.
- `branching(offspring, course, child)` repeats a pathway from parent to child, for an outbreak or dividing cells, where `child` is a delay or a `compete` with a `:birth` outcome.
- `uncertain(d; alpha = prior)` marks what to estimate, `shared` and `pool` tie parameters, and `composed_to_table` lists them.
- A record is a named tuple of event times with `missing` for unseen events, and the reserved fields `interval` (date width) and `obs_time` (cut-off).
- See [delay examples](examples-delays.md) for a scored pathway.

## Gotchas

- Written for `0.2`, where the node types are no longer exported, so build trees with the verbs above; `params_table` is `composed_to_table`, and `update(skeleton; ...)` is `fill_events`.
- Gamma and Weibull parameters are named `:alpha` and `:theta`, and Exponential `:theta`, so old chains cannot be read back.
- An event is named after the step that ends in it, and an unnamed first event is `origin`, not `event_1`; `event_names(tree)` lists them.
- Include the first event in a record of dates, as `missing` if unknown: without it, `(incubation = 2.0, report = 5.0)` can be read as two durations, without an error.
- `compete` refuses two or more discrete delays; race continuous delays and give records `interval = 1`.
- A `choose` inside a tree is an error until `instantiate` picks one of its options; censored leaves need `using CensoredDistributions`; Julia `1.12` is the minimum.
