# `ModifiedDistributions.jl`

<!-- generated:start -->
Wrappers for Distributions.jl univariate distributions that each change one behaviour — rescaling, likelihood weighting, hazard modification, or a forward transform — while everything else keeps working, plus the generic `get_dist` unwrap protocol.

- Docs: `https://modifieddistributions.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ModifiedDistributions.jl` (MIT licence).
- Registered version: `0.1.0`; check yours with `Pkg.status("ModifiedDistributions")`, and look names up with `@doc` and `names(ModifiedDistributions)`.
- Extensions load with `using ComposedDistributions`, `using ConvolvedDistributions, EpiAwareADTools` or `using QuadGK`.
<!-- generated:end -->

## When to Use It

Use `ModifiedDistributions.jl` for generic distribution modifiers such as affine transforms, weighting, thinning, and cumulative transforms.
Use `CensoredDistributions.jl` for epidemiological censoring and truncation and `ReparameterisedDistributions.jl` for switching parameterisations.

## Gotchas

- Integration with composed graphs, convolutions, and quadrature comes from the extensions listed above, and activates only once those packages are loaded.
