# `CensoredDistributions.jl`

<!-- generated:start -->
Primary event censored distributions for Distributions.jl.

- Docs: `https://censoreddistributions.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/CensoredDistributions.jl` (MIT licence).
- Registered version: `0.2.22`; check yours with `Pkg.status("CensoredDistributions")`, and look names up with `@doc` and `names(CensoredDistributions)`.
- Extensions load with `using ChainRulesCore`, `using ChainRulesCore, Mooncake`, `using Enzyme`, `using ForwardDiff`, `using Integrals` or `using ReverseDiff`.
<!-- generated:end -->

## When to Use It

For delays whose dates are known only to the day, or that are cut off by the end of the data.
Use `ConvolvedDistributions.jl` for sums of delays, `ModifiedDistributions.jl` for `weight`, and `DistributionsInference.jl` to fit.

- `double_interval_censored(d, Uniform(0, 1); upper, interval = 1)` is the usual delay between two dates; `upper` can hold one value for each record.
- `primary_censored(d, primary)` and `interval_censored(d, width)` are its parts; apply them in that order, and truncate between them.
- See [delay examples](examples-delays.md), the [FAQ](https://censoreddistributions.epiaware.org/stable/getting-started/faq.html), and [fitting with Turing](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/fitting-with-turing.html).

## Gotchas

- Written for `0.3`.
- The primary event is a positional argument, `method` is the only solver keyword, and Julia `1.12` is the minimum.
- `convolve_series` is now `ComposableRecurrences.Convolution`, and `weight` is in `ModifiedDistributions.jl`.
- Interval censoring a count distribution gives exact probabilities, which differ from `0.2`, so recompute stored values.
- In `0.2.22`, ForwardDiff gave a wrong gradient without an error for `interval_censored` with estimated boundaries and a value exactly on one, so rerun those fits.
- `using Integrals` is no longer needed.
