# `ModifiedDistributions.jl`

<!-- generated:start -->
Wrappers for Distributions.jl univariate distributions that each change one behaviour — rescaling, likelihood weighting, hazard modification, or a forward transform — while everything else keeps working, plus the generic `get_dist` unwrap protocol.

- Docs: `https://modifieddistributions.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ModifiedDistributions.jl` (MIT licence).
- Registered version: `0.1.0`; check yours with `Pkg.status("ModifiedDistributions")`, and look names up with `@doc` and `names(ModifiedDistributions)`.
- Extensions load with `using ComposedDistributions`, `using ConvolvedDistributions, EpiAwareADTools` or `using QuadGK`.
<!-- generated:end -->

## When to Use It

For changing a distribution without writing a new one: shift, scale, weight, thin, tilt, or alter its hazard.
Use `CensoredDistributions.jl` for censoring and `ReparameterisedDistributions.jl` for a mean and standard deviation.

- `affine(d; scale, shift)`, `weight(d, n)` for `n` identical records, and `tilt` for exponential growth or decline.
- `thin(d, p)` is an event that happens with probability `p`; `occurrence_probability` and `is_defective` report it.
- `modify` changes the hazard by an effect, `piecewise_effect` lets the effect change over time, and `conditioned_on(d, f; prob)` keeps the values where `f` is true.

## Gotchas

- Written for `0.2`; `total_mass` is now `occurrence_probability`, `weight` replaces the version in `CensoredDistributions.jl`, and Julia `1.12` is the minimum.
- `thin(d, p)` scales `pdf` and `cdf` by `p`, and `rand` returns `missing` with probability `1 - p`, so handle `missing` in simulations.
- For a delay in whole days, `modify` is an error if it takes a hazard above one, so use `link = ModifiedDistributions.LogitLink`.
- `0.1.0` could be wrong without a warning for `modify` and `affine` on a distribution such as `censored(d; lower = 0)`, so rerun fits that used them.
- `modify` in `0.1.0` could also be wrong without a warning for a negative added hazard on a long-tailed delay, and for draws with a function effect on a distribution with no lower limit, such as a `Normal`.
- `delay_hazard` in `0.1.0` could go far above one, without a warning, when the days ran past where the delay has any probability, so stop the days there.
- A distribution censored like that takes the `log` or `identity` link only; `LogitLink` is an error.
- Put a weight on the result, as in `weight(convolved(a, b), 3.0)`, because a weight inside `convolved` or `difference` is an error.
