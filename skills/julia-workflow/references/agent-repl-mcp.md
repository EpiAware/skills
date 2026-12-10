# Optional Warm Julia REPL over MCP (`AgentREPL.jl`)

A warm Julia MCP session keeps one Julia worker alive across edits so startup and compilation cost is paid once instead of on every `julia -e` call.
This setup is optional, and plain `julia --project=.` commands remain valid whenever the user prefers not to install an MCP server.
This repository never ships a root or plugin `mcp_config.json` or `.mcp.json` because clients such as Antigravity start plugin MCP servers automatically.

## 1. Read-Only Check

Inspect existing state before recommending changes.

1. Check whether `julia-repl` MCP tools (`eval`, `revise`, `info`, `activate`, `pkg`, `session`, `reset`) are already present in the current agent session.
2. If not present, check whether `@AgentREPL` is already installed without modifying anything.

```bash
julia --project=@AgentREPL -e 'using Pkg; Pkg.status()' 2>/dev/null || echo "AgentREPL env not installed"
```

3. Identify which MCP config scope the user's client uses (`.mcp.json` for project scope or `~/.claude.json` for user scope in Claude Code, or `~/.gemini/config/mcp_config.json` in Antigravity).

## 2. Explicit Consent Gate

Before installing `https://github.com/samtalki/AgentREPL.jl` or editing any MCP config file, show the user the repository URL, the exact installation commands, and the exact MCP command or JSON block below without truncation.
Explain clearly that the server runs a local stdio Julia process using roughly 1 GB of resident memory per connected client and executes code on the user's machine.
Proceed only after the user explicitly confirms.
If they decline, leave configs untouched and continue with plain `julia --project=.`.

## 3. Installing `AgentREPL.jl` in `@AgentREPL`

Install `AgentREPL.jl` into its own shared environment so `julia --project=@AgentREPL` requires no absolute paths, survives `juliaup` upgrades, and works on macOS and Linux.
Prefer pinning a reviewed tag or commit SHA when installing third-party code that executes locally.

```julia
using Pkg
Pkg.activate("AgentREPL"; shared = true)
Pkg.add(url = "https://github.com/samtalki/AgentREPL.jl", rev = "<tag-or-sha>")
Pkg.instantiate()
Pkg.precompile()
Pkg.activate()
```

If the user explicitly prefers tracking the moving `main` branch instead of a pinned revision, substitute `Pkg.develop(url = "https://github.com/samtalki/AgentREPL.jl")`.

## 4. Registering the `julia-repl` MCP Server

Register the server only after confirmation, then ask the user to restart or reload their agent client so the new server connects.

For Claude Code, prefer the supported CLI command (`--scope user` writes to `~/.claude.json`, or `--scope project` writes to `.mcp.json`).

```bash
claude mcp add julia-repl --scope user \
  -e JULIA_REPL_PROJECT=. \
  -e JULIA_REPL_HIGHLIGHT=false \
  -e JULIA_REPL_OUTPUT_FORMAT=plain \
  -- julia --project=@AgentREPL -e 'using AgentREPL; AgentREPL.start_server(project_dir = get(ENV, "JULIA_REPL_PROJECT", "."))'
```

For project-scoped `.mcp.json` or Antigravity `~/.gemini/config/mcp_config.json`, add the `julia-repl` entry under `mcpServers`.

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
2. Method edits reload cleanly with `revise`, while struct reloading requires Revise >= 3.16 with the `revise_structs` preference enabled, so call `reset` after struct edits or whenever session state looks inconsistent.
3. If the project uses `TestItemRunner`, filter suites while iterating in the warm worker so feedback stays fast.

```julia
@run_package_tests filter = ti -> contains(ti.filename, "delay")
@run_package_tests filter = ti -> ti.name == "my test item"
@run_package_tests filter = ti -> :unit in ti.tags
```

4. Switch to a cold process via `pkg` (`action="test"`) or `julia --project=. -e 'using Pkg; Pkg.test()'` whenever verifying before a commit, reporting final numbers, or measuring startup, time-to-first-execution, or precompilation.
5. Remember that each client speaks stdio to a private worker (~1 GB resident before package loads), so destroy unused named sessions with `session` (`action="destroy"`) on shared hosts.
