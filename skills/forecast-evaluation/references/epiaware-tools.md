# Optional EpiAware Julia Tools for Forecast Evaluation

Load this reference only if the user asks for EpiAware tool options or chooses Julia.
For Julia installation, `--project=.` environments, and optional warm REPL setup over MCP, use the `julia-workflow` skill if installed (or see `https://github.com/EpiAware/skills/blob/main/skills/julia-workflow/SKILL.md`).

## Package Mapping

| Evaluation task | EpiAware Julia package | Entry points |
|---|---|---|
| Multivariate trajectory scores | `ScoringRules.jl` | `es(X, y)`, `vs(X, y; p = 0.5)`, `mmds(X, y)` on `d × m` matrices |
| Univariate sample and parametric scores | `ScoringRules.jl` | `crps(dat, y)`, `logs(dat, y)`, `dss(dat, y)`, `rps` |
| Quantile and interval scores (WIS) | `ScoringRules.jl` | `2 * quantile_score(q_levels, q_vals, y)` (default `reduce = mean`), `interval_score(l, u, y, level)` |
| Extreme-outcome threshold weighting | `ScoringRules.jl` | `twcrps`, `owcrps`, `twes`, `owes`, `twvs`, `owvs`, `clogs` |
| Transformed scale (`log(y + 1)`) | Base Julia + `ScoringRules.jl` | `es(log1p.(X), log1p.(y))`, `crps(log1p.(dat), log1p(y))` |

## Notes

- `ScoringRules.jl` uses the negative (lower-is-better) orientation and EDF ensemble estimators (`1/m^2` spread term).
- When comparing models with unequal draw counts `m`, compute the fair spread adjustment (`1/(m(m - 1))`) on top of the same ensemble matrix.
- Upstream repository and documentation: `https://github.com/EpiAware/ScoringRules.jl` and `https://epiaware.org/ScoringRules.jl/stable/`.
