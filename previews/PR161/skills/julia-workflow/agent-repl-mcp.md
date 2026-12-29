# Optional Warm Julia REPL over MCP (`AgentREPL.jl`)

A warm Julia MCP session keeps one Julia worker alive across edits so startup and compilation cost is paid once. Follow the consent gate and iterate-hot, verify-cold rules in [../SKILL.md](index.md) before installing or editing any MCP config.

## 1. Read-Only Check and Consent

Run read-only checks first: verify whether `julia-repl` MCP tools are already loaded, check `@AgentREPL`, and identify the client MCP config (`.mcp.json`, `~/.claude.json`, or `~/.gemini/config/mcp_config.json`).

```bash
julia --project=@AgentREPL -e 'using Pkg; Pkg.status()' 2>/dev/null || echo "AgentREPL env not installed"
```

Before proceeding, show the user the repository URL (`https://github.com/samtalki/AgentREPL.jl`), exact commands, and MCP JSON snippet below, noting that each connected client runs a local stdio Julia process (~1 GB resident memory), and wait for explicit confirmation.

## 2. Installing `AgentREPL.jl` in `@AgentREPL`

Install into the shared `@AgentREPL` environment so `julia --project=@AgentREPL` stays path-free across `juliaup` upgrades; prefer a pinned tag or commit SHA (or `Pkg.develop` only if the user explicitly requests `main`).

```julia
using Pkg
Pkg.activate("AgentREPL"; shared = true)
Pkg.add(url = "https://github.com/samtalki/AgentREPL.jl", rev = "<tag-or-sha>")
Pkg.instantiate()
Pkg.precompile()
Pkg.activate()
```

## 3. Registering the `julia-repl` MCP Server

Register after confirmation, then ask the user to reload their client. For Claude Code, prefer `claude mcp add` (`--scope user` for `~/.claude.json` or `--scope project` for `.mcp.json`).

```bash
claude mcp add julia-repl --scope user \
  -e JULIA_REPL_PROJECT=. \
  -e JULIA_REPL_HIGHLIGHT=false \
  -e JULIA_REPL_OUTPUT_FORMAT=plain \
  -- julia --project=@AgentREPL -e 'using AgentREPL; AgentREPL.start_server(project_dir = get(ENV, "JULIA_REPL_PROJECT", "."))'
```

For `.mcp.json` or Antigravity `~/.gemini/config/mcp_config.json`, add `julia-repl` under `mcpServers`.

```json
{
  "mcpServers": {
    "julia-repl": {
      "command": "julia",
      "args": [
        "--project=@AgentREPL",
        "-e",
        "using AgentREPL; AgentREPL.start_server(project_dir = get(ENV, \"JULIA_REPL_PROJECT\", \".\"))"
      ],
      "env": {
        "JULIA_REPL_PROJECT": ".",
        "JULIA_REPL_HIGHLIGHT": "false",
        "JULIA_REPL_OUTPUT_FORMAT": "plain"
      }
    }
  }
}
```

## 4. Operating and Verifying

| Tool       | Purpose                                                                                                 |
|:---------- |:------------------------------------------------------------------------------------------------------- |
| `eval`     | Run Julia expressions in the warm worker (`code`)                                                       |
| `revise`   | Reload edited files (`action="revise"`) or track a script (`action="includet"`)                         |
| `info`     | Inspect Julia version, active project, worker PID, and variables                                        |
| `activate` | Switch project (`path`), followed by `pkg` (`action="instantiate"`)                                     |
| `pkg`      | Manage dependencies or run cold tests (`add`, `rm`, `status`, `update`, `test`, `develop`)              |
| `session`  | Create or destroy named sessions (`action`, `name`)                                                     |
| `reset`    | Restart a clean worker (needed after struct edits unless Revise &gt;= 3.16 `revise_structs` is enabled) |

Ask before calling `log_viewer` because it opens a terminal window. Filter `TestItemRunner` suites while iterating hot, then run cold `pkg` (`action="test"`) or `Pkg.test()` per [../SKILL.md](index.md) before committing or reporting results.

```julia
@run_package_tests filter = ti -> contains(ti.filename, "delay")
@run_package_tests filter = ti -> :unit in ti.tags
```
