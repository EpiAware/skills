# `CensoredDistributions.jl`
- Stable docs: `https://censoreddistributions.epiaware.org/stable/` (`getting-started/` and `llms.txt` when published).

- GitHub: `https://github.com/EpiAware/CensoredDistributions.jl` (MIT licence).

## Package Boundary

Use `CensoredDistributions.jl` for primary, secondary, and double interval censoring, right truncation, and right censoring of delay distributions. Use `ConvolvedDistributions.jl` for sums of delays, `ModifiedDistributions.jl` for generic modifiers, and `DistributionsInference.jl` for fitting helpers.

## Tutorials and FAQ
- [Frequently asked questions](https://censoreddistributions.epiaware.org/stable/getting-started/faq.html) covering common censoring, truncation, and solver patterns.

- Tutorials: [analytical primary-censored CDFs](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/analytical-primarycensored-cdfs.html), [exponentially tilted primary events](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/exponentially-tilted-primary-events.html), [fitting with Turing](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/fitting-with-turing.html), and [AD backends](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/ad-backends.html).

## Gotchas and Live Lookup
- Check operation ordering carefully (primary censoring, then truncation, then secondary interval censoring).

- Numerical quadrature and AD extensions activate only after loading trigger packages (`using Integrals`, `using ChainRulesCore`, `using Enzyme`, or `using Mooncake`).

- **Breaking (`dev`, `0.3`):** `PrimaryCensored` wraps `ConvolvedDistributions.Convolved`, which becomes a hard dependency, and the Integrals and ConvolvedDistributions extensions, `convolve_series`, and `Weighted` are removed.

- Check the installed version with `Pkg.status("CensoredDistributions")` and inspect constructors and solvers via `@doc` and `names(CensoredDistributions)`.
