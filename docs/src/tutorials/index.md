# [Quickstart](@id tutorials)

This page is for epidemiologists and model developers using `EpiAware/skills` for the first time, and for maintainers verifying the repository.
Client installation commands for Claude Code, `agentskills.io`, and Antigravity live on the [home page](../index.md).

## Choose Your Starting Point

- Work step by step with an agent in [Use a skill in an interactive session](@ref how-to-interactive).
- Hand a whole analysis to an agent in [Delegate a whole analysis to an agent](@ref how-to-delegated).
- Share skills and run agent reviews in [Share skills across a team and in CI](@ref how-to-team-ci).
- Run several skills in order in [Chain several skills in one workflow](@ref how-to-chaining).
- Browse all thirteen shipped skills and cross-skill handoffs in the [Skills catalogue](@ref skills-overview).

## How a Domain Skill Runs

Each domain skill runs through five sequential stages gated by a markdown analysis log in your project.

1. Audit the target estimand, data resolution, ascertainment direction, and active biases.
2. Specify candidate latent and observation models, check algorithmic scaling, and list required fixtures.
3. Verify the isolated core module against static canonical fixtures using commit-before-reveal logging.
4. Fit the real data, inspect diagnostics, run observed-scale visual predictive checks, and compare models.
5. Complete the honest domain checklist and export uncertainty-preserving handoff artefacts.

## Where to Go Next

- Inspect the two-tier protocol and anti-reward-hacking controls in [Verification architecture](@ref fixtures-overview) and the [Fixture catalogue](@ref fixtures-catalogue).
- Read the Julia linting and fixture-generator interface in the [Public API](@ref public-api).
- Follow repository setup, testing, and authoring rules in the [Developer overview](@ref developer-overview).
- Report bugs or suggest improvements on [GitHub](https://github.com/EpiAware/skills).
