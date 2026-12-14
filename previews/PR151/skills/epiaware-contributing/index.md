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

## Package Boundaries

Keep each package focused on one composable layer. For the canonical ten-package modelling inventory and package roles, load the `epiaware-packages` skill (or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)). Shared contributor infrastructure lives in `EpiAwareADTools.jl` (AD testing hooks) and `EpiAwarePackageTools.jl` (`ADRegistry`, scaffolding, QA checks, and docs tooling). Place new censoring code in `CensoredDistributions.jl`, generic distribution modifiers in `ModifiedDistributions.jl`, renewal or convolution operators in `ComposableRecurrences.jl`, and Turing model blocks in `ComposableTuringIDModels.jl`. Never add a PPL or `ComposableTuringIDModels.jl` dependency to a distribution-level package.

## Reference Modules

Read only the reference file that matches your task.
- Read [package-tooling-and-qa.md](package-tooling-and-qa.md) when adopting or syncing `EpiAwarePackageTools`, running `Taskfile.yml`, Runic, JET, or quality checks, configuring `DocumenterVitepress`, or checking design principles.

- Read [ad-and-workflows.md](ad-and-workflows.md) when implementing AD-safe hooks with `EpiAwareADTools.jl`, testing `test/ad/` `ADRegistry` backends, choosing a dev branch as the PR base, or following `ColPrac` worktree, PR, and `julia-workflow` rules.
