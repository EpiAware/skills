# Optional EpiAware Julia Tools

Read this file only when the user asks for EpiAware tooling or chooses Julia for forecast evaluation.
If the user needs help setting up `juliaup`, `--project=.`, or a warm `AgentREPL.jl` session, refer to the opt-in `julia-workflow` skill.

## `ScoringRules.jl`

[ScoringRules.jl](https://github.com/EpiAware/ScoringRules.jl) implements lower-is-better univariate and multivariate proper scoring rules in pure Julia:

- `es(X, y)`: multivariate energy score for a `d x m` ensemble matrix `X` (columns are members) and length-`d` observation vector `y`.
- `vs(X, y; p = 0.5)`: multivariate variogram score of order `p` (`p = 0.5` default, `p = 1.0` sensitivity).
- `crps(dat, y; method = :edf)`: univariate ensemble CRPS (`:edf` default).
- `quantile_score(q_levels, q_forecasts, y)`: mean pinball loss across quantile levels (`2 * quantile_score(...)` equals WIS on a symmetric quantile grid).
- `interval_score(lower, upper, y, level)`: interval score at nominal coverage `level` (for example `0.5` or `0.9`).

## Usage Reminder

Ensure `X` passes `d` targets as rows and `m` ensemble draws as columns before calling `es` or `vs`, and apply `log1p` consistently to both `X` and `y` when scoring on the `log(y + 1)` scale.
