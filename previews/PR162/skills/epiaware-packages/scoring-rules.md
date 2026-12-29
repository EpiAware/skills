# `ScoringRules.jl`
- Stable docs: `https://epiaware.org/ScoringRules.jl/stable/` (`getting-started/`, `guide/`, and `llms.txt` when published).

- GitHub: `https://github.com/EpiAware/ScoringRules.jl` (GPL-2.0-or-later licence).

## Package Boundary

Use `ScoringRules.jl` for proper probabilistic scoring rules including CRPS, quantile score, WIS, energy score, variogram score, and threshold-weighted scores. Use the `forecast-evaluation` skill for workflow rules covering visual criticism, vintage discipline, and collective relative scores.

## Guides and Gotchas
- Key guides: [scoring rules reference](https://epiaware.org/ScoringRules.jl/stable/guide/scoring-rules-reference.html), [input modes](https://epiaware.org/ScoringRules.jl/stable/guide/input-modes.html), and [differences from R](https://epiaware.org/ScoringRules.jl/stable/guide/differences-from-r.html).

- Note the project-path docs URL (`epiaware.org/ScoringRules.jl/stable/`), not a package subdomain.

- Check licence compatibility because this package uses GPL-2.0-or-later rather than MIT.

- Scores are negatively oriented (lower is better) with empirical EDF spread by default, and `quantile_score` defaults to `reduce = mean`.

## Live Lookup

Check the installed version with `Pkg.status("ScoringRules")`. Inspect live scoring functions via `@doc` and `names(ScoringRules)`.
