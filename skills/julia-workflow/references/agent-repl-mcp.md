# Optional Warm Julia REPL over MCP (`AgentREPL.jl`)

A warm Julia MCP session keeps one Julia worker alive across edits so startup and compilation cost is paid once instead of on every `julia -e` call.
This setup is optional, and plain `julia --project=.` commands remain valid whenever the user prefers not to install an MCP server.

## 1. Read-Only Check

Inspect existing state before recommending changes.

1. Check whether `julia-repl` MCP tools (`eval`, `revise`, `info`, `activate`, `pkg`, `session`, `reset`) are already present in the current agent session.
2. If not present, check whether `@AgentREPL` is already installed without modifying anything.

```bash
julia --project=@AgentREPL -e 'using Pkg; Pkg.status()' 2>/dev/null || echo "AgentREPL env not installed"
```

3. Identify which MCP config file the user's client uses (for example `~/.claude/settings.json` or `.mcp.json` for Claude Code, or `~/.gemini/config/mcp_config.json` for Antigravity).

## 2. Explicit Consent Gate

Before installing `AgentREPL.jl` or editing any MCP config file, show the user the exact installation commands and exact JSON block below without truncation.
Explain clearly that the server runs a local stdio Julia process using roughly 1 GB of resident memory per connected client and executes code on the user's machine.
Proceed only after the user explicitly confirms.
If they decline, leave configs untouched and continue with plain `julia --project=.`.

## 3. Installing `AgentREPL.jl` in `@AgentREPL`

Install `AgentREPL.jl` from GitHub into its own shared environment so `julia --project=@AgentREPL` requires no absolute paths, survives `juliaup` upgrades, and works on macOS and Linux.

```julia
using Pkg
Pkg.activate("AgentREPL"; shared = true)
Pkg.develop(url = "https://github.com/samtalki/AgentREPL.jl")
Pkg.instantiate()
Pkg.precompile()
Pkg.activate()
```

## 4. Registering the `julia-repl` MCP Server

Add the `julia-repl` entry under `mcpServers` in the user's chosen MCP configuration file only after confirmation, then ask the user to restart or reload their agent client so the new server connects.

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

## 5. Operating the Warm Session

The server activates `JULIA_REPL_PROJECT` on startup, so inside a repository the active project is already `.`.

| Tool | Purpose |
| :--- | :--- |
| `eval` | Run Julia expressions in the warm worker (`code`) |
| `revise` | Reload edited package files (`action="revise"`) or track a script once (`action="includet"`) |
| `info` | Inspect Julia version, active project, worker PID, and defined variables |
| `activate` | Switch project (`path`), followed by `pkg` with `action="instantiate"` |
| `pkg` | Manage dependencies or run cold package tests (`add`, `rm`, `status`, `update`, `test`, `develop`) |
| `session` | Create or destroy isolated named sessions (`action`, `name`) |
| `reset` | Terminate the worker and start a clean process |

Ask before calling `log_viewer` because it opens a terminal window in the user's session.

## 6. Iterate Hot, Verify Cold

Use the warm session for fast iteration, then verify in a fresh process before finishing.

1. Edit `.jl` source files and call `revise` (`action="revise"`) before re-running `eval`.
2. Call `reset` whenever a struct edit or reload leaves session state inconsistent.
3. Filter `TestItemRunner` suites while iterating in the warm worker so feedback stays fast.

```julia
@run_package_tests filter = ti -> contains(ti.filename, "delay")
@run_package_tests filter = ti -> ti.name == "my test item"
@run_package_tests filter = ti -> :unit in ti.tags
```

4. Switch to a cold process via `pkg` (`action="test"`) or `julia --project=. -e 'using Pkg; Pkg.test()'` whenever verifying before a commit, reporting final numbers, or measuring startup, time-to-first-execution, or precompilation.
5. Remember that each client speaks stdio to a private worker (~1 GB resident before package loads), so destroy unused named sessions with `session` (`action="destroy"`) on shared hosts.
