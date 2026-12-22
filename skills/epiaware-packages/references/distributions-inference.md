# `DistributionsInference.jl`

<!-- generated:start -->
The inference layer for the EpiAware composable-modelling stack.

- Docs: `https://distributionsinference.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/DistributionsInference.jl` (MIT licence).
- Registered version: `0.1.0`. Check yours with `Pkg.status("DistributionsInference")`, and look names up with `@doc` and `names(DistributionsInference)`.
- Extensions load with `using Bijectors`, `using ComposedDistributions`, `using DynamicPPL`, `using DynamicPPL, FlexiChains`, `using FlexiChains`, `using Mooncake` or `using Optim`.
<!-- generated:end -->

## When to Use It

For fitting a distribution to data without writing a model, and getting a distribution back.
Use `ComposableTuringIDModels.jl` or `Turing.jl` for a whole epidemic model.

- `with_priors(d; priors = Dict(:alpha => prior))` chooses what to estimate; `parameter_rows(d)` lists the parameters.
- `to_wren(d, data)` and `to_turing(d, data)` make a model to sample, and `to_logdensity(d, data; unconstrained = true)` a target for `Optim`.
- `loglik = f` scores the data with your own `f(d, data)`; `from_inference(d, chain, mean)` returns one distribution, and `each = true` one for each draw.
- Import these by name, because only `with_priors`, `parameter_rows`, and `NegBin` are exported; see [fitting examples](examples-delays.md).

## Gotchas

- Written for `0.2`, not released when this card was written.
- `distribution_to_turing`, `distribution_to_wren`, and `distribution_to_logdensity` are `to_turing`, `to_wren`, and `to_logdensity`; `inference_to_distribution` is `from_inference`; `optimise_distribution` is gone, so pass `to_logdensity` to the optimiser.
- `to_wren` needs `using Wren`, `to_turing` needs `using DynamicPPL` or `using Turing`, and `unconstrained = true` needs `using Bijectors`.
- For a distribution of your own, define `ComposedDistributions.param_supports` to give the range of each parameter.
- Start with `ForwardDiff`, and do not compile `ReverseDiff` tapes, which can give wrong gradients.
