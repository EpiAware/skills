# EpiAwareSkills

Method- and tool-neutral agent skills for infectious disease modelling, backed by static canonical verification fixtures and Julia maintainer tooling.

## Why EpiAwareSkills?
- Enforce literature-grounded statistical checklists across linelist auditing, delays, transmission pairs, growth rates, nowcasting, reproduction numbers, severity, forecasting, and evaluation without locking users into any language or inference method.

- Verify core epidemiological model logic against committed static CSV and JSON fixtures using commit-before-reveal protocols that block reward hacking.

- Ship portable skills under `skills/` that load progressively across Antigravity, Claude Code, and `agentskills.io`-compatible clients with zero Julia or Python dependency for skill users.

- Regenerate and audit every static fixture, manifest, and checksum deterministically in CI using `EpiAwareSkills` and the EpiAware Julia package ecosystem.

## Getting started

Pick and install individual domain skills (`linelist-data-audit`, `delay-distribution`, `transmission-pairs`, `growth-rate-estimation`, `nowcasting`, `rt-estimation`, `epidemic-forecasting`, `forecast-evaluation`, or `severity-estimation`) plus the `modelling-workflow` orchestrator. Add optional tooling skills (`epiaware-packages`, `julia-workflow`, or `epiaware-contributing`) when using Julia or EpiAware packages, or install the full `epiaware-skills` bundle.

In Claude Code, add the marketplace once and install individual skills or the full bundle.

```bash
claude plugin marketplace add EpiAware/skills

# Install only the skills you need
claude plugin install delay-distribution@epiaware-skills
claude plugin install rt-estimation@epiaware-skills

# Or install the full bundle
claude plugin install epiaware-skills@epiaware-skills
```

Install either the full bundle or individual skills, not both, so Claude Code registers each skill once.

With the `agentskills.io` CLI (`npx skills`), list available skills and install one at a time.

```bash
npx skills add EpiAware/skills --list
npx skills add EpiAware/skills --skill delay-distribution
```

The first command prints every available skill name and the second installs one skill into your client.

In Antigravity, load selected skills from a local clone by adding an `include_only` list to `.agents/skills.json` or `~/.gemini/config/skills.json`.

```json
{
  "entries": [
    {
      "path": "/path/to/EpiAware/skills/skills",
      "include_only": ["delay-distribution", "rt-estimation"]
    }
  ]
}
```

Antigravity loads only the listed skill directories and keeps every other skill out of context.

Maintainers use the root Julia package `EpiAwareSkills` to verify skill manifests, prose lint rules, and fixture checksums.

```julia
using EpiAwareSkills

res = lint_skills_repo()
(;
    ok = res.ok,
    skills = length(res.checked_skills),
    l1_tokens = res.l1_footprint.total_approx_tokens,
)
```

```ansi
(ok = true, skills = 13, l1_tokens = 1680)
```

The returned named tuple reports overall repository validity, the number of checked skills, and the combined Level 1 frontmatter token footprint.

## Related packages
- [CensoredDistributions.jl](https://censoreddistributions.epiaware.org/stable/) generates and verifies exact double-interval-censored, truncated, and right-censored delay fixtures.

- [ComposableRecurrences.jl](https://composablerecurrences.epiaware.org/dev/) generates deterministic renewal and delay-convolution fixtures for growth-rate, reproduction-number, nowcasting, forecasting, and severity estimation.

- [ScoringRules.jl](https://epiaware.org/ScoringRules.jl/stable/) generates multivariate energy, variogram, and proper-scoring fixtures for forecast evaluation.

- [EpiAwarePackageTools.jl](https://epiawarepackagetools.epiaware.org/stable/) manages the shared CI workflows, Runic formatting, QA suite, and documentation build for this repository.

## Where to learn more
- [Template guide](https://github.com/EpiAware/skills/blob/main/templates/domain-skill/README.md)

- [GitHub Issues](https://github.com/EpiAware/skills/issues)

- [GitHub Repository](https://github.com/EpiAware/skills)

## Part of the EpiAware ecosystem

EpiAwareSkills is part of [EpiAware](https://epiaware.org), a set of composable tools for infectious disease modelling. See the [other packages](https://github.com/EpiAware) in the ecosystem.

## Contributing

We welcome contributions and new contributors! Please open an issue or pull request on [GitHub](https://github.com/EpiAware/skills). This package follows [ColPrac](https://github.com/SciML/ColPrac) and is formatted with [Runic](https://github.com/fredrikekre/Runic.jl).

## How to cite

If you use EpiAwareSkills in your work, please cite it. Citation metadata lives in [`CITATION.cff`](https://github.com/EpiAware/skills/blob/main/CITATION.cff), which GitHub renders as a "Cite this repository" button on the repository page.

## Code of conduct

Please note that the EpiAwareSkills project is released with a [Contributor Code of Conduct](https://github.com/EpiAware/.github/blob/main/CODE_OF_CONDUCT.md). By contributing, you agree to abide by its terms.
