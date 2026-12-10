# [Developer overview](@id developer-overview)

This page is for anyone working on `EpiAwareSkills` itself.
It covers getting the code, running the tests, formatting and building the docs.
Each step lists the [Task](https://taskfile.dev) target first and the plain Julia command after it.

## Get the code

```sh
git clone https://github.com/EpiAware/skills.git
cd skills
task setup
```

`task setup` instantiates the package, test, docs and other environments.
Without Task, instantiate each one you need, for example `julia --project=test -e 'using Pkg; Pkg.instantiate()'`.

## Run the tests

Tests are `@testitem`s under `test/`, run by [TestItemRunner](https://github.com/julia-vscode/TestItemRunner.jl).

| Task | Without Task | Runs |
|---|---|---|
| `task test` | `julia --project=. -e 'using Pkg; Pkg.test()'` | Every test |
| `task test-fast` | `julia --project=test test/runtests.jl skip_quality` | Every test but the quality checks |
| `task test-quality` | `julia --project=test test/runtests.jl quality_only` | Only the quality checks |

To run some items, filter them by file or name.

```sh
julia --project=test -e 'using TestItemRunner; @run_package_tests filter = ti -> occursin("my_feature", ti.filename)'
```

## Add a new skill

Scaffold a new domain skill, test stub, and docs page from the template, then regenerate `.claude-plugin/marketplace.json`.

```sh
julia --project=. -e 'using EpiAwareSkills; scaffold_skill("my-domain"); sync_skill_manifests()'
```

Pass `kind = :tooling` for lightweight workflow skills.
After rebasing onto `main`, run `julia --project=. -e 'using EpiAwareSkills; sync_skill_manifests()'` to regenerate `.claude-plugin/marketplace.json` deterministically.
Register the new docs page under `PACKAGE_SECTIONS` in `docs/docs_config.jl` when adding a documentation entry.

## Format and pre-commit

Code is formatted with [Runic](https://github.com/fredrikekre/Runic.jl), from its own environment in `test/formatter`.
Run `task format`, or without Task:

```sh
julia --project=test/formatter -e 'using Pkg; Pkg.instantiate(); using Runic; exit(Runic.main(["-i", "src", "test"]))'
```

Run `pre-commit install` once so the hooks run on every commit.
`task precommit` runs them on all files.

## Validate cross-client manifests

`Pkg.test()` validates Antigravity manifests, the Claude Code marketplace contract, `agentskills.io` structure, and Level 1 frontmatter budgets offline.
Run the full validator locally, including `claude plugin validate --strict` and `skills` CLI per-skill isolation smoke tests, before changing manifests or skill routers.

```sh
julia --project=. dev/validate_cross_client.jl --with-cli
```

Omit `--with-cli` to run only the offline Julia checks.
GitHub Actions runs this check on pull requests touching `skills/`, `plugin.json`, `.agents/`, or `.claude-plugin/` via `.github/workflows/skills-validate.yaml`.

## Build the docs

Run `task docs-fast`, or `JULIA_NUM_THREADS=auto julia --project=docs docs/make.jl --skip-notebooks`.
`task docs` also runs the tutorials.

## Audit `epiaware-packages` URLs

`Pkg.test()` stays offline and verifies the URL audit logic with mocked HTTP responses.
Run the live audit script locally when updating package cards under `skills/epiaware-packages/`.

```sh
julia dev/audit_epiaware_urls.jl
```

The script extracts every `epiaware.org` `stable/` URL from `skills/epiaware-packages/`, verifies HTTP 200 with retries on transient errors, and reports `/stable/llms.txt` availability for each package.
Pass `--allow-transient` to warn rather than fail when retries are exhausted on transient network errors, or `--require-llms` to fail when a `/stable/llms.txt` endpoint is missing.
GitHub Actions runs this check weekly and on manual dispatch via `.github/workflows/epiaware-packages-url-audit.yml`.

## Before you open a pull request

`task dev` formats, runs pre-commit and the fast tests, and builds the docs.
Then read [Contributing](contributing.md).
