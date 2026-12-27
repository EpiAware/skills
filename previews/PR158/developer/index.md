# Developer overview

This page is for anyone working on `EpiAwareSkills` itself. It covers getting the code, running the tests, formatting and building the docs. Each step lists the [Task](https://taskfile.dev) target first and the plain Julia command after it.

## Get the code

```sh
git clone https://github.com/EpiAware/skills.git
cd skills
task setup
```

`task setup` instantiates the package, test, docs and other environments. Without Task, instantiate each one you need, for example `julia --project=test -e 'using Pkg; Pkg.instantiate()'`.

## Run the tests

Tests are `@testitem`s under `test/`, run by [TestItemRunner](https://github.com/julia-vscode/TestItemRunner.jl).

|                Task |                                         Without Task |                              Runs |
| -------------------:| ----------------------------------------------------:| ---------------------------------:|
|         `task test` |       `julia --project=. -e 'using Pkg; Pkg.test()'` |                        Every test |
|    `task test-fast` | `julia --project=test test/runtests.jl skip_quality` | Every test but the quality checks |
| `task test-quality` | `julia --project=test test/runtests.jl quality_only` |           Only the quality checks |

To run some items, filter them by file or name.

```sh
julia --project=test -e 'using TestItemRunner; @run_package_tests filter = ti -> occursin("my_feature", ti.filename)'
```

## Add a new skill

Scaffold a new domain skill and test stub from the template, then regenerate `.claude-plugin/marketplace.json`.

```sh
julia --project=. -e 'using EpiAwareSkills; scaffold_skill("my-domain"); sync_skill_manifests()'
```

Pass `kind = :tooling` for lightweight workflow skills. After rebasing onto `main`, run `julia --project=. -e 'using EpiAwareSkills; sync_skill_manifests()'` to regenerate `.claude-plugin/marketplace.json` deterministically. Add one catalogue row linking `skills/<name>/SKILL.md` to `docs/src/skills/index.md` so the documentation stays in sync with shipped skills.

## Regenerate and calibrate fixtures

Deterministic fixture generators live under `src/fixtures/` (with public helpers documented in [Public API](/lib/public#public-api)), and each generator updates `SHA256SUMS` via [`write_sha256sums`](/lib/public#EpiAwareSkills.write_sha256sums). When updating a generator or rotating seeds, re-run the generator (or `dev/rotate_seeds.jl`), update the pinned `SHA256SUMS` digest in that skill's `SKILL.md`, format with Runic, and run `task test` before committing. Non-CI calibration scripts live under `dev/calibration/delay_distribution.jl`, `dev/calibration/nowcasting.jl`, and `dev/calibration/rt_estimation.jl` using `dev/calibration/Project.toml` and do not run during `Pkg.test()`.

## Format and pre-commit

Code is formatted with [Runic](https://github.com/fredrikekre/Runic.jl), from its own environment in `test/formatter`. Run `task format`, or without Task:

```sh
julia --project=test/formatter -e 'using Pkg; Pkg.instantiate(); using Runic; exit(Runic.main(["-i", "src", "test"]))'
```

Run `pre-commit install` once so the hooks run on every commit. `task precommit` runs them on all files.

## Validate cross-client manifests

`Pkg.test()` validates Antigravity manifests, the Claude Code marketplace contract, `agentskills.io` structure, and Level 1 frontmatter budgets offline. Run the full validator locally, including `claude plugin validate --strict` and `skills` CLI per-skill isolation smoke tests, before changing manifests or skill routers.

```sh
julia --project=. dev/validate_cross_client.jl --with-cli
```

Omit `--with-cli` to run only the offline Julia checks. GitHub Actions runs this check on pull requests touching `skills/`, `plugin.json`, `.agents/`, or `.claude-plugin/` via `.github/workflows/skills-validate.yaml`.

## Build the docs

Run `task docs-fast`, or `JULIA_NUM_THREADS=auto julia --project=docs docs/make.jl --skip-notebooks`. `task docs` also runs the tutorials.

## Audit `epiaware-packages` URLs

`Pkg.test()` stays offline and verifies the URL audit logic with mocked HTTP responses. Run the live audit script locally when updating package cards under `skills/epiaware-packages/`.

```sh
julia dev/audit_epiaware_urls.jl
```

The script extracts every `epiaware.org` `stable/` and `dev/` URL from `skills/epiaware-packages/`, verifies HTTP 200 with retries on transient errors, and reports `llms.txt` availability for each package. Pass `--allow-transient` to warn rather than fail when retries are exhausted on transient network errors, or `--require-llms` to fail when an `llms.txt` endpoint is missing. GitHub Actions runs this check weekly and on manual dispatch via `.github/workflows/epiaware-packages-url-audit.yml`.

## Update the package cards

Part of each card in `skills/epiaware-packages/` is generated from the package's repository. It sits between the `generated` markers, so do not edit it by hand. The rest of the card is written by hand, and the script never changes it.

```sh
julia dev/update_cards.jl
```

The script edits the cards in place and starts a card for any package without one, once its docs are published. It needs the GitHub CLI. Tests fail while a card still says `STILL TO WRITE`. Add a package that needs no card to `dev/packages_without_card.toml`, with the reason.

The weekly workflow above runs the script and keeps one pull request with the changes. It stops if anyone else has committed to that pull request's branch, and works again once the branch is merged and deleted.

## Before you open a pull request

`task dev` formats, runs pre-commit and the fast tests, and builds the docs. Then read [Contributing](contributing.md).
