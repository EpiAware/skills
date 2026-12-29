# Contributing to EpiAware Julia Packages

> - **Skill**: `epiaware-contributing`
>
> - **Description**: Signposts package boundaries, EpiAwarePackageTools scaffolding, quality checks, EpiAwareADTools, and ColPrac contribution workflows when developing or contributing to EpiAware Julia packages. Use only when creating, editing, testing, or releasing packages in the EpiAware Julia ecosystem. Do not use for end-user epidemiological modelling, non-EpiAware codebases, or general Julia installation without package development.
>
> - **Licence**: MIT
>
> - **Source**: [`skills/epiaware-contributing/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/epiaware-contributing/SKILL.md)
>
>

This skill signposts existing `EpiAware` tooling and standards instead of duplicating package documentation. Read the [ecosystem design](https://epiaware.org/approaches/) and [package standards](https://epiawarepackagetools.epiaware.org/stable/reference/standards) when planning cross-package changes.

## Before Opening an Issue or Pull Request

Read and follow the EpiAware [use of AI tools](https://github.com/EpiAware/.github/blob/main/CONTRIBUTING.md#use-of-ai-tools) policy and the [governance](https://github.com/EpiAware/.github/blob/main/GOVERNANCE.md) document before you post anything. Agree every change with a maintainer on an issue before opening a pull request, and link that issue. Start each issue or pull request with a short summary a person has read, put other AI-written text in an `AI-supported detail` dropdown, and name the tools and models used. Say that you are an agent and name the person responsible. Maintainers close pull requests that do not link an agreed issue.

## Package Boundaries

Keep each package focused on one composable layer. For the canonical ten-package modelling inventory and package roles, load the `epiaware-packages` skill (or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)). Shared contributor infrastructure lives in `EpiAwareADTools.jl` (AD testing hooks) and `EpiAwarePackageTools.jl` (`ADRegistry`, scaffolding, QA checks, and docs tooling). Place new censoring code in `CensoredDistributions.jl`, generic distribution modifiers in `ModifiedDistributions.jl`, renewal or convolution operators in `ComposableRecurrences.jl`, and Turing model blocks in `ComposableTuringIDModels.jl`.

## Reference Modules

Read only the reference file that matches your task.
- Read [package-tooling-and-qa.md](package-tooling-and-qa.md) when adopting or syncing `EpiAwarePackageTools`, running `Taskfile.yml`, Runic, JET, or quality checks, or configuring `DocumenterVitepress`.

- Read [ad-and-workflows.md](ad-and-workflows.md) when implementing AD-safe hooks with `EpiAwareADTools.jl`, testing `test/ad/` `ADRegistry` backends, or following `ColPrac` worktree, PR, and `julia-workflow` rules.
