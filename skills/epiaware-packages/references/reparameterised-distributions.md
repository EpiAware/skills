# `ReparameterisedDistributions.jl`

<!-- generated:start -->
Parameter-convention switches for Distributions.jl.

- Docs: `https://reparameteriseddistributions.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ReparameterisedDistributions.jl` (MIT licence).
- Registered version: `0.3.0`; check yours with `Pkg.status("ReparameterisedDistributions")`, and look names up with `@doc` and `names(ReparameterisedDistributions)`.
- Extensions load with `using Enzyme`, `using ForwardDiff`, `using Mooncake`, `using Roots` or `using Test`.
<!-- generated:end -->

## When to Use It

For giving a delay a mean and standard deviation in place of a shape and scale, so that priors go on numbers people know.
Use `ModifiedDistributions.jl` for other changes and `CensoredDistributions.jl` for censoring.

- `reparameterise(Gamma; mean = 8.0, sd = 3.0)` returns a distribution with those parameters.
- `native(d)` gives back the usual form, and `rescale(d, k)` multiplies its mean by `k`.
- `ReparameterisedDistributions.valid_moments` checks a pair of values before use.

## Gotchas

- In a fit, pass `check_args = false`, so an impossible value scores `-Inf` and does not stop the run.
- Families without a closed form need `using Roots`; AD rules load with `using Enzyme` or `using Mooncake`.
- The next release needs Julia `1.12`.
