# AD Safety, `ADRegistry` Testing, and Contribution Workflow

Follow this guide when implementing differentiable components or contributing pull requests across `EpiAware` packages.

## 1. AD Safety with `EpiAwareADTools.jl`

Place shared AD rules in `EpiAwareADTools.jl` rather than duplicating backend-specific fixes inside downstream packages ([EpiAwareADTools docs](https://epiawareadtools.epiaware.org/stable/)). Document every rule with the upstream package or issue where the permanent fix belongs so it can be removed once fixed upstream.

| Surface family     | Helpers                                                                           | Purpose                                                      |
|:------------------ |:--------------------------------------------------------------------------------- |:------------------------------------------------------------ |
| Tape stripping     | `primal`, `primal_distribution`                                                   | Keep non-differentiable hyperparameters off the AD path      |
| AD-safe hooks      | `cdf_ad_safe`, `logcdf_ad_safe`, `ccdf_ad_safe`, `logccdf_ad_safe`, `pdf_ad_safe` | Overload differentiable CDF and PDF calls for wrapper types  |
| Explicit opt-out   | `nondifferentiable`                                                               | Mark a user-facing function intentionally non-differentiable |
| Discrete sums      | `logsumexp_stream`                                                                | Accumulate unbounded discrete log-sum-exp safely under AD    |
| Reparameterisation | `fixed_draw`, `ad_eltype`                                                         | Pin random draws and resolve accumulator element types       |

## 2. Multi-Backend AD Testing (`test/ad/`)

Numerical packages scaffolded with `ad = true` isolate AD dependencies inside `test/ad/` so `ForwardDiff`, `ReverseDiff`, `Enzyme`, and `Mooncake` do not bloat the main test environment.
- Define scenarios, backend lists, and broken or skipped entries in package-owned `test/ad/scenarios.jl` and `ADFixtures` implementing the `ADRegistry` contract.

- Keep managed `test/ad/setup.jl` and `test/ad/runtests.jl` wired to `EpiAwarePackageTools` helpers (`test_working_backend`, `test_partial_backend`, `check_broken`, `run_selected`).

- Run the full AD matrix with `task test-ad` or target one CI backend tag with `TAG=enzyme_reverse task test-ad-backend`.

- Note that an unmatched backend tag errors loudly rather than reporting green, preventing silent empty CI runs.

- Publish the registry's broken and skip entries with `ad_backend_support_table`.

The standard covers seven backends.

| Backend                  | CI tag                 |
|:------------------------ |:---------------------- |
| `ForwardDiff`            | `forwarddiff`          |
| `ReverseDiff` (tape)     | `reversediff`          |
| `ReverseDiff` (compiled) | `reversediff_compiled` |
| `Mooncake` forward       | `mooncake_forward`     |
| `Mooncake` reverse       | `mooncake_reverse`     |
| `Enzyme` forward         | `enzyme_forward`       |
| `Enzyme` reverse         | `enzyme_reverse`       |

Aim for zero broken and zero skip entries. Run `Enzyme` in strict mode everywhere, with no runtime activity (`set_runtime_activity` or the `enzyme_*_runtime` tags). Fix AD gaps with rules, not broken entries. Put rules shared across packages in `EpiAwareADTools.jl`. Keep package-specific rules in the package, as `ComposableRecurrences.jl` does with the `pullback!` rules in its `Mooncake` extension. Report each upstream bug as an issue on the upstream package. Every remaining broken or skip entry needs a comment giving the reason and the upstream issue, and maintainer sign-off in the pull request.

## 3. Git Worktrees, `ColPrac`, and Local Julia Iteration

All `EpiAware` packages follow [ColPrac](https://github.com/SciML/ColPrac) for collaborative pull requests.
1. Branch isolated worktrees inside the repository (`worktrees/<branch>`) and open focused pull requests instead of pushing directly to `main`.

2. Check repository-local `AGENTS.md`, `CLAUDE.md`, and `test/package/qa_config.jl` before changing public APIs or managed files.

3. For Julia toolchain setup (`juliaup`, `--project=.`) or an optional warm `AgentREPL.jl` MCP session, use the `julia-workflow` skill if installed, or read [julia-workflow](https://github.com/EpiAware/skills/blob/main/skills/julia-workflow/SKILL.md).

4. Iterate hot with `eval` and `revise` in a warm REPL when configured, then run `task format` and a cold `julia --project=. -e 'using Pkg; Pkg.test()'` (plus `task test-ad` for numerical packages) before pushing or opening a PR.

Packages with a dev branch take contributor and agent pull requests into that branch, not `main`. Most use `dev`, and `ComposableTuringIDModels.jl` uses `composable-recurrences`. A maintainer merges the dev branch into `main` for each release. Check the repository's branches and its open release pull requests before choosing a base.

## 4. Pull Request and Review Hygiene

Keep pull requests focused, easy to scan, and safe across stacked dependencies.
- Format PR descriptions with progressive disclosure using a short summary above the fold and `<details>` blocks below for file lists and verification logs.

- Stack dependent PRs against their upstream PR branch with `--base`, and state the `git rebase --onto origin/main <old-base-tip>` command in the PR body in case the base squash-merges.

- Resolve review threads only after committing and verifying the fix on the branch.
