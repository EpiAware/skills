# `ModifiedDistributions.jl`
- Live docs: `https://modifieddistributions.epiaware.org/dev/` (`getting-started/` and `llms.txt` when published; no tagged release yet).

- GitHub: `https://github.com/EpiAware/ModifiedDistributions.jl` (MIT licence).

## Package Boundary

Use `ModifiedDistributions.jl` for generic distribution modifiers such as affine transforms, weighting, thinning, and cumulative transforms. Use `CensoredDistributions.jl` for epidemiological censoring and truncation and `ReparameterisedDistributions.jl` for switching parameterisations.

## Gotchas and Extension Triggers
- Integration with composed graphs, convolutions, and quadrature activates only after loading trigger packages (`using ComposedDistributions`, `using ConvolvedDistributions`, or `using QuadGK`).

## Next Release (`dev` Branch)
- **Breaking:** `thin(dist, p)` is a defective law: `pdf` and `cdf` scale by `p`, `cdf(d, Inf) == p`, and `rand` returns `missing` with probability `1 - p`.

- **Breaking:** `total_mass` is replaced by `occurrence_probability` (owned by `ConvolvedDistributions.jl`) and `is_defective`.

- **Breaking:** Julia `1.12` is the minimum, and `ConvolvedDistributions.jl` becomes a hard dependency.

## Live Lookup

Check the installed version with `Pkg.status("ModifiedDistributions")`. Inspect current modifier functions via `@doc` and `names(ModifiedDistributions)`.
