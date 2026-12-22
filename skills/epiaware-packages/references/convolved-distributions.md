# `ConvolvedDistributions.jl`

<!-- generated:start -->
Raw-distribution convolution and shared numeric quadrature for any `Distributions.jl` distribution.

- Docs: `https://convolveddistributions.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ConvolvedDistributions.jl` (MIT licence).
- Registered version: `0.4.2`. Check yours with `Pkg.status("ConvolvedDistributions")`, and look names up with `@doc` and `names(ConvolvedDistributions)`.
- Extensions load with `using ChainRulesCore`, `using ChainRulesCore, Mooncake`, `using Enzyme`, `using Integrals` or `using Optimization, OptimizationOptimJL`.
<!-- generated:end -->

## When to Use It

For the sum, difference, product, or ratio of delays, such as incubation plus onset to report.
Use `CensoredDistributions.jl` when the result is also censored, and `ComposableRecurrences.jl` to spread a daily count over a delay.

- `convolved(a, b)` is the sum, `difference(a, b)` can be negative, and `product`, `ratio`, `compound`, and `mixed` cover the rest.
- `AnalyticalSolver`, `NumericSolver`, and `FourierSolver` choose the method; the default picks a closed form where there is one.
- `ConvolvedDistributions.occurrence_probability(d)` is the chance that the event happens at all, and `cdf(d, Inf)` equals it.

## Gotchas

- Written for `0.5`, not released when this card was written.
- Numerical sums, differences, products, and ratios could be wrong without a warning in `0.4.2`, so rerun fits that used them.
- `convolve_series(d, x)` is now `ComposableRecurrences.Convolution(d; lags)(x)`, and `delay_masses` is in `ComposableRecurrences.jl`.
- `total_mass` is now `occurrence_probability`; Julia `1.12` is the minimum.
