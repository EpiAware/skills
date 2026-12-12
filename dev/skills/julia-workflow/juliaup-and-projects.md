# Juliaup and Project Environment Discipline

Follow this guide when a user chooses Julia and asks for installation, channel selection, or project environment setup.

## 1. Read-Only Inspection

Check what is already available before proposing any installation or edits.

```bash
command -v juliaup || true
command -v julia || true
julia --version || true
juliaup status || true
ls -la Project.toml Manifest.toml 2>/dev/null || true
```

Report the detected Julia version, channel list, and whether the current directory already contains `Project.toml`. Stop and ask for explicit user agreement before running any install or mutating command below.

## 2. Installing and Updating Julia with `juliaup`

Prefer `juliaup` over manual tarballs or system package managers so multiple channels can coexist cleanly and the `julia` shim survives version upgrades.
- On macOS or Linux, propose running `curl -fsSL https://install.julialang.org | sh` only after the user agrees.

- On Windows, propose `winget install --name Julia --id 9NJNWW8PVKMN -e -s msstore` only after the user agrees.

- Add or switch channels explicitly once `juliaup` is present.

```bash
juliaup add release
juliaup default release
juliaup update
```

Use `juliaup add lts` if the project targets the long-term support channel, or `juliaup override set <channel>` to pin a specific repository directory without changing the machine default. Reference the plain `julia` executable on `PATH` in scripts and MCP configs rather than hardcoding a versioned path under `~/.julia/juliaup/`.

## 3. Project Environment Discipline

Always scope work to the repository project with `--project=.` instead of adding dependencies to the default global environment (`@v1.x`).

```bash
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. -e 'using Pkg; Pkg.status()'
```

Keep these habits across analysis scripts and packages.
- Commit `Project.toml` with explicit `[compat]` bounds for libraries and reproducible analyses.

- Commit `Manifest.toml` for standalone analyses and apps that require exact reproducibility, and omit it for reusable library packages.

- Keep project dependencies out of `@v1.x`.

- Place global developer utilities in dedicated named shared environments such as `@AgentREPL` (`--project=@AgentREPL`).

- When dependency resolution fails after a Julia upgrade, inspect `Pkg.status()` first and ask before running `Pkg.resolve()` or `Pkg.update()`.

## 4. Cold Verification

Before committing code or reporting final modelling results, run the test suite or script in a fresh Julia process so no result depends on leftover REPL state.

```bash
julia --project=. -e 'using Pkg; Pkg.test()'
```
