# `ScoringRules.jl`

<!-- generated:start -->
Proper scoring rules for evaluating probabilistic forecasts in Julia.

- Docs: `https://epiaware.org/ScoringRules.jl/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ScoringRules.jl` (GPL-2.0-or-later licence).
- Registered version: `1.0.0`; check yours with `Pkg.status("ScoringRules")`, and look names up with `@doc` and `names(ScoringRules)`.
<!-- generated:end -->

## When to Use It

Use `ScoringRules.jl` for proper probabilistic scoring rules including CRPS, quantile score, WIS, energy score, variogram score, and threshold-weighted scores.
Use the `forecast-evaluation` skill for workflow rules covering visual criticism, vintage discipline, and collective relative scores.

## Gotchas

- Key guides: [scoring rules reference](https://epiaware.org/ScoringRules.jl/stable/guide/scoring-rules-reference.html), [input modes](https://epiaware.org/ScoringRules.jl/stable/guide/input-modes.html), and [differences from R](https://epiaware.org/ScoringRules.jl/stable/guide/differences-from-r.html).
- Note the project-path docs URL (`epiaware.org/ScoringRules.jl/stable/`), not a package subdomain.
- Check licence compatibility because this package uses GPL-2.0-or-later rather than MIT.
- Scores are negatively oriented (lower is better) with empirical EDF spread by default, and `quantile_score` defaults to `reduce = mean`.
