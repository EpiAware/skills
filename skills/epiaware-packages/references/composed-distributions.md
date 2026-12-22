# `ComposedDistributions.jl`

<!-- generated:start -->
A verb grammar for n-ary composition over any `Distributions.jl` distribution.

- Docs: `https://composeddistributions.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ComposedDistributions.jl` (MIT licence).
- Registered version: `0.1.1`. Check yours with `Pkg.status("ComposedDistributions")`, and look names up with `@doc` and `names(ComposedDistributions)`.
- Extensions load with `using Bijectors` or `using Mooncake`.
<!-- generated:end -->

## When to Use It

Use `ComposedDistributions.jl` to build compositional event graphs combining multiple distributions in sequence, in parallel, or under competing risks.
Use `ConvolvedDistributions.jl` for simple delay sums and `LoweredDistributions.jl` to lower composed graphs to ODE, CTMC, or jump representations.

## Gotchas

- AD support comes from the extensions listed above, and activates only once those packages are loaded.
- Load `ComposedDistributions` alongside `DistributionsInference` when using parameter codecs for composed graphs.
