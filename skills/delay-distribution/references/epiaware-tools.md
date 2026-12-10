# Optional EpiAware Julia Tools for Delay Estimation

Load this file ONLY when the user has not chosen a toolchain, asks for tool options, or opts into EpiAware Julia packages.
Nothing in the core five-stage workflow requires Julia or these packages.

## Task-to-Package Map (EpiAware Ecosystem)

| Delay modelling task | EpiAware Julia package | Role |
| :--- | :--- | :--- |
| Double interval censoring, right truncation (`primary_censored \|> truncated \|> interval_censored`), `ExponentiallyTilted` primary events, signed support | `CensoredDistributions.jl` | Exact analytical and quadrature DIC distributions compatible with `Distributions.jl` and AD backends. |
| Convolving multi-stage delays (e.g. infection-to-onset + onset-to-report) | `ConvolvedDistributions.jl` | Exact and numerical sums of independent delay distributions. |
| Composing mixture, shifted, or transformed delay distributions | `ComposedDistributions.jl` / `ModifiedDistributions.jl` | Modular delay transformations and mixtures (e.g. disjoint exposures or subgroups). |
| Lowering custom distributions for fast AD-friendly evaluation | `LoweredDistributions.jl` | Performance-oriented lowered representations for probabilistic programs. |
| Standalone MLE / MAP / Turing inference and diagnostics for distributions | `DistributionsInference.jl` | Unified frequentist and Bayesian fitting utilities for censored distributions. |
| Automatic-differentiation compatibility helpers | `EpiAwareADTools.jl` | AD-safe primitives shared across EpiAware distribution packages. |

## Julia Environment Setup

If the user opts into Julia and wants help configuring `juliaup`, `--project=.` environments, or a warm MCP REPL (`AgentREPL.jl`), invoke the separate opt-in `julia-workflow` skill (requires explicit user consent before installing or modifying anything).
