# Package Tooling, QA, and Documentation

Use `EpiAwarePackageTools.jl` to adopt and maintain shared CI, testing, formatting, and documentation machinery across `EpiAware` repositories. Read the full reference at [Infrastructure and template sync](https://epiawarepackagetools.epiaware.org/stable/explanation/infrastructure) and [Test infrastructure](https://epiawarepackagetools.epiaware.org/stable/explanation/test-infrastructure).

## 1. Scaffolding and Syncing

Adopt the shared kit once, then sync updates instead of copying workflow files by hand.
- Call `scaffold(pkgdir(MyPkg))` to adopt the standard tooling in an existing package.

- Call `scaffold_generate(...)` to create a brand-new package with `Project.toml`, module skeleton, and standard tooling.

- Call `EpiAwarePackageTools.update(pkgdir(MyPkg))` (`update` is `public`, not exported) to re-apply managed files and report drift.

- Keep `ad = true` (default) for numerical packages and pass `ad = false` for tooling or non-numerical repositories.

## 2. Managed, Package-Owned, and Hybrid Files

Check file headers before editing infrastructure files.
- Leave files marked `MANAGED by EpiAwarePackageTools.scaffold` untouched because scheduled template syncs overwrite them.

- Edit package-owned files freely (`test/package/qa_config.jl`, `docs/docs_config.jl`, unit tests, `CITATION.cff`, and README body outside markers).

- On hybrid files (`README.md`, `.gitignore`, `AGENTS.md`, `CLAUDE.md`), place package-specific notes outside the `<!-- ...:start -->` and `<!-- ...:end -->` markers.

- Add `# EPIAWARE_MANAGED_OVERRIDE: <reason>` (case-sensitive) only when a package genuinely needs to own a managed file.

- Remove that override marker later to hand the file back to the kit.

## 3. Standard `Taskfile.yml` Commands

Use `task` when a managed `Taskfile.yml` is present.

| Command                        | Purpose                                                         |
|:------------------------------ |:--------------------------------------------------------------- |
| `task test`                    | Run the full test suite (and AD tests when `ad = true`)         |
| `task test-fast`               | Run unit tests with `skip_quality` for fast local feedback      |
| `task test-quality`            | Run `:quality` checks only (`quality_only`)                     |
| `task test-jet`                | Run JET static analysis in its isolated `test/jet` environment  |
| `task format`                  | Format `src`, `test`, `docs`, `benchmark`, and `ext` with Runic |
| `task test-formatting`         | Check Runic formatting without modifying files                  |
| `task docs` / `task docs-fast` | Build the documentation site (or skip heavy notebooks)          |

Format all Julia code with `Runic` via `test/formatter`, never `JuliaFormatter`.

## 4. Testing, Imports, Docstrings, and Docs

Follow these package conventions checked automatically by `test/package/quality.jl`.
- Write tests as `@testitem` blocks under `test/` for `TestItemRunner`.

- Keep the managed `JuliaTestItems.toml` at the root so discovery stays inside `test/**` and nested `worktrees/` never shadow `@testsnippet`s.

- Configure Aqua, `ExplicitImports`, JET, and README checks in `test/package/qa_config.jl`, never by editing managed `test/package/quality.jl`.

- Keep all `using` and `import` statements explicit (`using Pkg: sym`) and centralised in `src/<Pkg>.jl` so `ExplicitImports` and import-centralisation checks pass.

- Wrap docstrings in `@doc raw"""` so LaTeX and backslashes need no escaping.

- Use `DocStringExtensions` templates with `# Arguments` and runnable `jldoctest` `# Examples` blocks verified by doctests.

- Configure tutorials, page layout, and linkcheck settings in package-owned `docs/docs_config.jl`.

- Keep the thin managed `docs/make.jl` calling `EpiAwarePackageTools.DocsBuild.build_docs` over Documenter and `DocumenterVitepress` so `docs/pages.jl` stays in sync.

## 5. Design Principles and Review Criteria

Apply the same bar during design, self-review, and automated pull request review.
- Keep packages PPL-agnostic: any distribution or tree fits through `DistributionsInference.jl` with `Turing`, `Wren`, or `Optim` from the same user code, changing only the backend.

- Keep distribution-level packages (the `*Distributions` packages and the planned `GenerationTime.jl` and `ReproductionNumber.jl`) free of any PPL or `ComposableTuringIDModels.jl` dependency.

- Write minimal code behind an expressive API with one obvious way to do each thing, no aliases, and few branching paths.

- Aim for clarity, modularity, and composability over local convenience.

- Build from existing ecosystem packages rather than re-implementing utilities locally.

- Report gaps in upstream packages as issues there instead of patching them locally.

- Accept duck-typed distribution inputs where concrete type bounds are unnecessary.

- Keep helpers concise and non-duplicated across modules and extensions.

- Fix AD gaps with rules, putting rules shared across packages in `EpiAwareADTools.jl`.

- Leave bare issue references out of source code docstrings and user-facing `docs/` pages.

## 6. Ecosystem Compatibility and Releases

Keep package manifests valid for General registry releases on Julia `1.12` and later.
- Omit `[sources]` blocks from root `Project.toml` files so `registrability` checks stay green.

- Verify lower dependency bounds locally and in `downgrade-compat` CI before tagging a release.

- Target Julia `1.12` or later as the ecosystem runtime and CI baseline.

- Never commit `Manifest.toml` files to package repositories.

- Never pin Julia or `Enzyme` to an exact version; state compat ranges instead.
