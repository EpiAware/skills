# Julia Workflow and Optional Warm REPL

> - **Skill**: `julia-workflow`
>
> - **Description**: Configure and operate a Julia development workflow using juliaup, –project=. environments, and an optional warm AgentREPL.jl MCP session. Use only when the user chooses Julia and asks for installation, project environment setup, or warm REPL and Revise workflow guidance. Do not use for non-Julia stacks, routine statistical modelling, or when the user's Julia environment is already working and they did not request setup help.
>
> - **Licence**: MIT
>
> - **Source**: [`skills/julia-workflow/SKILL.md`](https://github.com/EpiAware/skills/blob/main/skills/julia-workflow/SKILL.md)
>
>

This skill is opt-in and guides Julia toolchain setup, project-scoped environments, and warm REPL iteration.

## Consent Gate

Inspect the current machine and workspace with read-only commands before proposing any changes. Summarise what is already installed and show the exact commands and configuration edits you plan to run. Wait for explicit user confirmation before installing `juliaup`, changing Julia channels, adding packages, or editing MCP configuration files. If the user declines automated setup, print the manual steps and continue with plain `julia --project=.` commands. This repository never ships a root or plugin `mcp_config.json` or `.mcp.json` so MCP servers are never started without user consent.

## Reference Modules

Read only the reference file that matches the user's request.
- Read [juliaup-and-projects.md](juliaup-and-projects.md) when installing Julia, managing `juliaup` channels, activating `--project=.`, or diagnosing `Project.toml` and `Manifest.toml` issues.

- Read [agent-repl-mcp.md](agent-repl-mcp.md) when configuring the optional `AgentREPL.jl` MCP server in `@AgentREPL` or using warm `eval` and `revise` loops alongside cold `Pkg.test()`.

## Core Rules
1. Run Julia with `--project=.` inside repositories instead of installing project dependencies into the default global environment.

2. Keep optional developer tools such as `AgentREPL.jl` isolated in named shared environments like `@AgentREPL`.

3. Iterate hot in a warm session when configured, and verify cold in a fresh `julia --project=.` or `Pkg.test()` process before committing or reporting results.

4. Destroy unused named REPL sessions on shared machines because each active client holds a separate worker process.
