# `CensoredDistributions.jl`

<!-- generated:start -->
Primary event censored distributions for Distributions.jl.

- Docs: `https://censoreddistributions.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/CensoredDistributions.jl` (MIT licence).
- Registered version: `0.2.22`. Check yours with `Pkg.status("CensoredDistributions")`, and look names up with `@doc` and `names(CensoredDistributions)`.
- Extensions load with `using ChainRulesCore`, `using ChainRulesCore, Mooncake`, `using Enzyme`, `using ForwardDiff`, `using Integrals` or `using ReverseDiff`.
<!-- generated:end -->

## When to Use It

Use `CensoredDistributions.jl` for primary, secondary, and double interval censoring, right truncation, and right censoring of delay distributions.
Use `ConvolvedDistributions.jl` for sums of delays, `ModifiedDistributions.jl` for generic modifiers, and `DistributionsInference.jl` for fitting helpers.

## Gotchas

- Check operation ordering carefully (primary censoring, then truncation, then secondary interval censoring).
- Numerical quadrature and AD support come from the extensions listed above, and activate only once those packages are loaded.

## Tutorials and FAQ

- [Frequently asked questions](https://censoreddistributions.epiaware.org/stable/getting-started/faq.html) covering common censoring, truncation, and solver patterns.
- Tutorials: [analytical primary-censored CDFs](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/analytical-primarycensored-cdfs.html), [exponentially tilted primary events](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/exponentially-tilted-primary-events.html), [fitting with Turing](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/fitting-with-turing.html), and [AD backends](https://censoreddistributions.epiaware.org/stable/getting-started/tutorials/ad-backends.html).
