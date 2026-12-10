---
name: epiaware-contributing
description: Signposts package boundaries, EpiAwarePackageTools scaffolding, quality checks, EpiAwareADTools, and ColPrac contribution workflows when developing or contributing to EpiAware Julia packages. Use only when creating, editing, testing, or releasing packages in the EpiAware Julia ecosystem. Do not use for end-user epidemiological modelling, non-EpiAware codebases, or general Julia installation without package development.
license: MIT
---

# Contributing to EpiAware Julia Packages

This skill signposts existing `EpiAware` tooling and standards instead of duplicating package documentation.
Read the [ecosystem design](https://epiaware.org/approaches/) and [package standards](https://epiawarepackagetools.epiaware.org/stable/reference/standards) when planning cross-package changes.

## Package Boundaries

Keep each package focused on one composable layer.

| Layer | Packages |
| :--- | :--- |
| Distribution primitives and modifiers | `CensoredDistributions.jl`, `ComposedDistributions.jl`, `ConvolvedDistributions.jl`, `ModifiedDistributions.jl`, `LoweredDistributions.jl` |
| Inference and evaluation | `DistributionsInference.jl`, `ScoringRules.jl` |
| Temporal recurrences and Turing models | `ComposableRecurrences.jl`, `ComposableTuringIDModels.jl` |
| Shared AD and package infrastructure | `EpiAwareADTools.jl`, `EpiAwarePackageTools.jl` |

Place new censoring code in `CensoredDistributions.jl`, generic distribution modifiers in `ModifiedDistributions.jl`, renewal or convolution operators in `ComposableRecurrences.jl`, and Turing model blocks in `ComposableTuringIDModels.jl`.

## Reference Modules

Read only the reference file that matches your task.

- Read [package-tooling-and-qa.md](references/package-tooling-and-qa.md) when adopting or syncing `EpiAwarePackageTools`, running `Taskfile.yml`, Runic, JET, or quality checks, or configuring `DocumenterVitepress`.
- Read [ad-and-workflows.md](references/ad-and-workflows.md) when implementing AD-safe hooks with `EpiAwareADTools.jl`, testing `test/ad/` `ADRegistry` backends, or following `ColPrac` worktree, PR, and `julia-workflow` rules.
