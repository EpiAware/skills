# [Optional Julia, Package, and Contributing Skills](@id skill-tooling)

Three optional skills support EpiAware package users, Julia setups, and package contributors without intruding on tool-neutral modelling workflows.

## `epiaware-packages`

The `epiaware-packages` skill routes opt-in EpiAware Julia users to the right package and live documentation without mirroring API tables.

- Uses a compact ten-row routing table in `SKILL.md` paired with ten short per-package cards under `references/` so agents load only the 1 or 2 packages needed.
- Enforces a three-step live-lookup rule: fetch the package `llms.txt` endpoint (when available) or its `stable/` or `dev/` docs page, run `Pkg.status()`, and inspect `@doc` or `names(Pkg)`.
- Flags post-split package boundaries, weakdep extension triggers, `DistributionsInference.jl` `public` bindings (nothing exported), and the `epiaware.org/ScoringRules.jl/stable/` project-path URL.

## `julia-workflow`

The `julia-workflow` skill is strictly opt-in and activates only when a user chooses Julia and asks for setup or REPL help.

- Inspects the local machine with read-only commands before proposing any install or configuration change.
- Guides `juliaup` installation, channel pinning, and `--project=.` environment discipline.
- Shows exact, un-truncated commands and waits for explicit user confirmation before installing `AgentREPL.jl` into `@AgentREPL` or registering the `julia-repl` MCP server.
- Enforces the workflow rule to iterate hot with `eval` and `revise` while verifying cold with `Pkg.test()`.
- Never ships a root or plugin `mcp_config.json` or `.mcp.json` file in this repository so MCP servers cannot start without consent.

## `epiaware-contributing`

The `epiaware-contributing` skill signposts development conventions for contributors working on `EpiAware` Julia packages.

- Maps composable package boundaries across `CensoredDistributions.jl`, `ComposedDistributions.jl`, `ConvolvedDistributions.jl`, `ModifiedDistributions.jl`, `LoweredDistributions.jl`, `ReparameterisedDistributions.jl`, `DistributionsInference.jl`, `ComposableRecurrences.jl`, `ComposableTuringIDModels.jl`, `ScoringRules.jl`, `EpiAwareADTools.jl`, and `EpiAwarePackageTools.jl`.
- Signposts `EpiAwarePackageTools.scaffold` and `update`, managed versus package-owned files, `Taskfile.yml`, Runic formatting, `TestItemRunner`, `ExplicitImports`, `DocStringExtensions`, and `DocumenterVitepress`.
- Points contributors to `EpiAwareADTools.jl` (`test/ad/` `ADRegistry`), ColPrac pull request workflows, and `julia-workflow`.
