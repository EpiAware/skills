---
name: epiaware-packages
description: Routes users and agents to the right EpiAware Julia package, live documentation, and per-package extension gotchas without mirroring API tables. Use when a user opts into implementing or cross-checking epidemiological models with EpiAware Julia packages. Do not use for non-Julia stacks, method-neutral problem auditing before a user chooses EpiAware, or package-maintainer CI scaffolding (use epiaware-contributing).
license: MIT
---

# EpiAware Julia Packages

Use this skill only when the user opts into EpiAware Julia packages for implementation or an optional cross-check.
Read only the 1 or 2 package reference cards matching the user's task, and never load all thirteen cards at once.
For working code, read the examples for [delays and pathways](references/examples-delays.md) or [counts, reproduction numbers, and forecasts](references/examples-counts.md).

## Package Routing Table

| Task | Package | Reference card |
| :--- | :--- | :--- |
| Delay censoring, truncation, right censoring | `CensoredDistributions.jl` | [censored-distributions.md](references/censored-distributions.md) |
| Event graphs (sequential, parallel, competing) | `ComposedDistributions.jl` | [composed-distributions.md](references/composed-distributions.md) |
| Sums and convolutions of delay distributions | `ConvolvedDistributions.jl` | [convolved-distributions.md](references/convolved-distributions.md) |
| Affine, weighted, thinned, cumulative modifiers | `ModifiedDistributions.jl` | [modified-distributions.md](references/modified-distributions.md) |
| Lowering distributions to ODE, CTMC, or jumps | `LoweredDistributions.jl` | [lowered-distributions.md](references/lowered-distributions.md) |
| Switching distribution parameterisations | `ReparameterisedDistributions.jl` | [reparameterised-distributions.md](references/reparameterised-distributions.md) |
| Fitting distributions with Wren, Turing, or Optim | `DistributionsInference.jl` | [distributions-inference.md](references/distributions-inference.md) |
| Renewal models and spreading counts over a delay | `ComposableRecurrences.jl` | [composable-recurrences.md](references/composable-recurrences.md) |
| Composable Bayesian epidemic Turing models | `ComposableTuringIDModels.jl` | [composable-turing-id-models.md](references/composable-turing-id-models.md) |
| Proper probabilistic forecast scoring rules | `ScoringRules.jl` | [scoring-rules.md](references/scoring-rules.md) |
| Reproduction numbers, growth rates, outbreak end | `ReproductionNumber.jl` | [reproduction-number.md](references/reproduction-number.md) |
| Generation times and serial intervals | `GenerationTime.jl` | [generation-time.md](references/generation-time.md) |
| Time series models and forecasts | `ComposableTimeSeries.jl` | [composable-time-series.md](references/composable-time-series.md) |

## Live Lookup Rule

Follow these steps before writing package code.

1. Open the package card and fetch `<docs-root>/llms.txt` (when available) or the linked `stable/` or `dev/` documentation page.
2. Check the installed version in the user's project with `Pkg.status()` against the version the card was written for, because other versions can use different names.
3. Inspect live signatures with `@doc Pkg.sym`, `names(Pkg)`, or `pkgdir(Pkg)`, and never guess APIs from memory.
4. Read the installed package's `[extensions]` table in `joinpath(pkgdir(Pkg), "Project.toml")` to see which `using` triggers activate which methods.
5. With Enzyme forward, make data `const` or pass it as an argument, because an ordinary global can silently change the gradient (in `CensoredDistributions` `0.2.22`, `ComposableRecurrences` `0.2.0`, `ModifiedDistributions` `0.1.0` and `ComposableTuringIDModels` `0.1.2`).

For optional Julia toolchain or warm `AgentREPL.jl` setup, use the `julia-workflow` skill if installed, or read [julia-workflow](https://github.com/EpiAware/skills/blob/main/skills/julia-workflow/SKILL.md).
