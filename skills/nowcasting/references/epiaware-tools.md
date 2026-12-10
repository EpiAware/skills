# Opt-In EpiAware Julia Packages for Nowcasting

Read this file only if the user asks for tool recommendations or chooses the EpiAware Julia ecosystem.
Core nowcasting stages remain method- and language-neutral with zero Julia dependency.
For `juliaup`, `--project=.`, and optional warm `AgentREPL.jl` setup, use the standalone opt-in `julia-workflow` skill if installed.

## Task-to-Package Mapping

| Nowcasting Task | EpiAware Julia Package | Key Primitives |
|---|---|---|
| Discretise continuous reporting delays to 0-indexed PMFs (`d = 0..D`) | `CensoredDistributions.jl` | `double_interval_censored(d; primary_event = Uniform(0, 1), upper = D + 1, interval = 1)` |
| Build stationary or time-varying expected reporting triangles | `ComposableRecurrences.jl` | `Convolution(w)`, `Convolution(TimeVarying(W, Primary()))`, `contributions(delay, lambda; indexing = Primary(), stop = T)` |
| Compute exact per-day reporting completeness $F_s$ | `ComposableRecurrences.jl` | Transpose convolution `delay'(ones(T))` |
| Build report-date logit-hazard delays (day-of-week or holiday effects) | `ComposableRecurrences.jl` | `Derived`, `Survival`, `Increments`, `Normalised`, `TimeVarying(mass, Primary())` |
| Build joint Bayesian renewal + delay nowcasting models | `ComposableTuringIDModels.jl` | Composable Turing models built on `ComposableRecurrences.jl` |
| Compute proper univariate and multivariate scores (`crps`, `es`, `vs`, `interval_score`) | `ScoringRules.jl` | `crps(draws, y)`, `es(X, y)`, `vs(X, y)` (paired with the `forecast-evaluation` skill) |

## Indexing Note (`Primary()` vs `Secondary()`)

In `ComposableRecurrences.jl`, always wrap time-varying reporting delays with `TimeVarying(..., Primary())` so column `t` holds the delay PMF of reference cohort `t` and total expected reports per cohort are conserved.
Using default `Secondary()` indexing reads weights by report date and does not conserve cases across changing delays.
