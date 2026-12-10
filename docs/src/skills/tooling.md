# [Optional Julia and Contributing Skills](@id skill-tooling)

Two optional skills support Julia users and `EpiAware` package contributors without intruding on tool-neutral modelling workflows.

## `julia-workflow`

The `julia-workflow` skill is strictly opt-in and activates only when a user chooses Julia and asks for setup or REPL help.

- Inspects the local machine with read-only commands before proposing any install or configuration change.
- Guides `juliaup` installation, channel pinning, and `--project=.` environment discipline.
- Shows exact, un-truncated commands and waits for explicit user confirmation before installing `AgentREPL.jl` into `@AgentREPL` or registering the `julia-repl` MCP server.
- Enforces the workflow rule to iterate hot with `eval` and `revise` while verifying cold with `Pkg.test()`.
- Never ships a root or plugin `mcp_config.json` or `.mcp.json` file in this repository so MCP servers cannot start without consent.

## `epiaware-contributing`

The `epiaware-contributing` skill signposts development conventions for contributors working on `EpiAware` Julia packages.

- Maps composable package boundaries across `CensoredDistributions.jl`, `ComposedDistributions.jl`, `ConvolvedDistributions.jl`, `ModifiedDistributions.jl`, `LoweredDistributions.jl`, `DistributionsInference.jl`, `ComposableRecurrences.jl`, `ComposableTuringIDModels.jl`, `ScoringRules.jl`, `EpiAwareADTools.jl`, and `EpiAwarePackageTools.jl`.
- Signposts `EpiAwarePackageTools.scaffold` and `update`, managed versus package-owned files, `Taskfile.yml`, Runic formatting, `TestItemRunner`, `ExplicitImports`, `DocStringExtensions`, and `DocumenterVitepress`.
- Points contributors to `EpiAwareADTools.jl` (`test/ad/` `ADRegistry`), ColPrac pull request workflows, and `julia-workflow`.
