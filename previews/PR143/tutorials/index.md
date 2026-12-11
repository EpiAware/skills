# Quickstart

This page is for epidemiologists and model developers using `EpiAware/skills` for the first time, and for maintainers verifying the repository. Client installation commands for Claude Code, `agentskills.io`, and Antigravity live on the [home page](../index.md).

## Choose Your Starting Point
- Run an end-to-end delay-to-reproduction-number analysis in [Walkthrough: Delay Estimation to Rt Handoff](/tutorials/walkthroughs/delay-to-rt#tutorial-delay-to-rt).

- Run a right-truncated nowcast and scoring workflow in [Walkthrough: Nowcasting to Forecast Evaluation](/tutorials/walkthroughs/nowcast-to-evaluation#tutorial-nowcast-to-evaluation).

- Browse all thirteen shipped skills and cross-skill handoffs in the [Skills catalogue](/skills/index#skills-overview).

## How a Domain Skill Runs

Each domain skill runs through five sequential stages gated by a markdown analysis log in your project.
1. Audit the target estimand, data resolution, ascertainment direction, and active biases.

2. Specify candidate latent and observation models, check algorithmic scaling, and list required fixtures.

3. Verify the isolated core module against static canonical fixtures using commit-before-reveal logging.

4. Fit the real data, inspect diagnostics, run observed-scale visual predictive checks, and compare models.

5. Complete the honest domain checklist and export uncertainty-preserving handoff artefacts.

## Where to Go Next
- Inspect the two-tier protocol and anti-reward-hacking controls in [Verification architecture](/explanation/verification-architecture#fixtures-overview) and the [Fixture catalogue](/reference/fixture-catalogue#fixtures-catalogue).

- Read the Julia linting and fixture-generator interface in the [Public API](/lib/public#public-api).

- Follow repository setup, testing, and authoring rules in the [Developer overview](/developer/index#developer-overview).

- Report bugs or suggest improvements on [GitHub](https://github.com/EpiAware/skills).
