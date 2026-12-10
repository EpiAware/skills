# `ModifiedDistributions.jl`

- Live docs: `https://modifieddistributions.epiaware.org/dev/` (`getting-started/` and `llms.txt` when published; no tagged release yet).
- GitHub: `https://github.com/EpiAware/ModifiedDistributions.jl` (MIT licence).

## Package Boundary

Use `ModifiedDistributions.jl` for generic distribution modifiers such as affine transforms, weighting, thinning, and cumulative transforms.
Use `CensoredDistributions.jl` for epidemiological censoring and truncation and `ReparameterisedDistributions.jl` for switching parameterisations.

## Gotchas and Extension Triggers

- Keep generic modifiers distinct from censoring and reparameterisation packages.
- Integration with composed graphs, convolutions, and quadrature activates only after loading trigger packages (`using ComposedDistributions`, `using ConvolvedDistributions`, or `using QuadGK`).

## Live Lookup

Check the installed version with `Pkg.status("ModifiedDistributions")`.
Inspect current modifier functions via `@doc` and `names(ModifiedDistributions)`.
