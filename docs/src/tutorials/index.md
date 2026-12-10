# [Quickstart](@id tutorials)

`EpiAware/skills` distributes method- and tool-neutral agent skills for infectious disease modelling alongside static canonical verification fixtures.
Skill users never need Julia or Python to use a skill or check their model.
Maintainers use the root `EpiAwareSkills` Julia package to lint skill prose, verify manifests, and regenerate static fixtures deterministically.

## Install Individual Skills

Pick only the skills you want for your current task rather than loading every skill at once.

```bash
# agentskills.io / skills CLI (pick individual skills)
npx skills add EpiAware/skills --skill delay-distribution
npx skills add EpiAware/skills --skill rt-estimation
```

For Antigravity workspaces, list only the skills you want inside `.agents/skills.json`.

```json
{
  "entries": [
    {
      "path": "/path/to/EpiAware/skills/skills",
      "include_only": ["delay-distribution", "forecast-evaluation"]
    }
  ]
}
```

For Claude Code, add the marketplace once and install individual skills or the full bundle.
Install either the bundle or individual skills, not both.

```bash
claude plugin marketplace add EpiAware/skills

# Install only the skills you need
claude plugin install delay-distribution@epiaware-skills
claude plugin install rt-estimation@epiaware-skills

# Or install all seven skills together
claude plugin install epiaware-skills@epiaware-skills
```

## Run a Domain Workflow

Each domain skill runs through five sequential stages gated by a markdown analysis log in your project.

1. Audit the target estimand, data resolution, ascertainment direction, and active biases.
2. Specify candidate latent and observation models, check algorithmic scaling, and list required fixtures.
3. Verify the isolated core module against static canonical fixtures using commit-before-reveal logging.
4. Fit the real data, inspect diagnostics, run observed-scale visual predictive checks, and compare models.
5. Complete the honest domain checklist and export uncertainty-preserving handoff artefacts.

## Verify the Repository (Maintainers)

Maintainers run `EpiAwareSkills` to check manifests, prose rules, links, and fixture checksums.

```julia
using EpiAwareSkills

res = lint_skills_repo()
@assert res.ok
```

## Where to Go Next

- Browse all seven skills in the [Skills overview](@ref skills-overview).
- Inspect the canonical test suites in [Fixtures and known-good solutions](@ref fixtures-overview).
- Read the Julia linting and generator interface in the [Public API](@ref public-api).
- Report bugs or suggest improvements on [GitHub](https://github.com/EpiAware/skills).
