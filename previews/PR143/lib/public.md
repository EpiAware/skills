# Public API — EpiAwareSkills.jl

    EpiAwareSkills

Maintainer and CI tooling for the `EpiAware/skills` repository, providing
deterministic fixture generators, SHA-256 verification helpers, and skill
repository linters.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> lint_skills_repo().ok
true
```

## `FIXTURE_SCHEMA_VERSION`

    FIXTURE_SCHEMA_VERSION

Current fixture JSON schema version stamped on every skill fixture
`data/manifest.json`, `reference/tier1/*.json`, and `reference/tier2/*.json`.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> FIXTURE_SCHEMA_VERSION == "1.0"
true
```

## `lint_skills_repo`

    lint_skills_repo(root::AbstractString = pkgdir(EpiAwareSkills))

Run repository-wide validation checks for `EpiAware/skills`, including zero
Python files, zero auto-started MCP configs, valid plugin and fixture JSON
manifests, manifest version parity with `Project.toml`, portable `SKILL.md`
frontmatter, absence of nested `SKILL.md` files, in-skill relative markdown
links, non-overlapping EpiAware prose checks (UK English and one sentence per
line; banned words and 40-word limits live in `EpiAwarePackageTools`),
data-vs-reference separation, `fixture_schema_version` validation, `SHA256SUMS`
parity, and pinned `SHA256SUMS` digests in `SKILL.md`.

# Arguments
- `root::AbstractString`: Repository root directory to lint. Defaults to `pkgdir(EpiAwareSkills)`.

# Returns
- `NamedTuple`: `(ok::Bool, errors::Vector{String}, checked_skills::Vector{String}, l1_footprint::NamedTuple)`.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> lint_skills_repo().ok
true
```

## `scaffold_skill`

    scaffold_skill(name::AbstractString; kind::Symbol = :domain, root::AbstractString = pkgdir(EpiAwareSkills), description::Union{Nothing, AbstractString} = nothing, force::Bool = false)

Create a new skill skeleton under `skills/<name>/` (with `SKILL.md` and
`references/`) and a `@testitem` stub at `test/skills/test_<slug>.jl`.

Run [`sync_skill_manifests`](@ref) afterwards to regenerate
`.claude-plugin/marketplace.json` deterministically, and add a row to
`docs/src/skills/index.md`.

# Arguments
- `name::AbstractString`: Lowercase kebab-case skill name (up to 64 characters, e.g. `"serology-analysis"`).
- `kind::Symbol`: Skill layout kind, either `:domain` (five-stage modelling template) or `:tooling` (lightweight workflow skill). Defaults to `:domain`.
- `root::AbstractString`: Repository root directory. Defaults to `pkgdir(EpiAwareSkills)`.
- `description::Union{Nothing, AbstractString}`: Optional frontmatter description override. Defaults to `nothing`.
- `force::Bool`: Overwrite an existing `skills/<name>/SKILL.md` when `true`. Defaults to `false`.

# Returns
- `NamedTuple`: `(skill::String, kind::Symbol, created::Vector{String})`.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           res = scaffold_skill("demo-domain"; root = dir)
           res.skill == "demo-domain" &&
               isfile(joinpath(dir, "skills", "demo-domain", "SKILL.md"))
       end
true
```

## `sync_skill_manifests`

    sync_skill_manifests(root::AbstractString = pkgdir(EpiAwareSkills); check::Bool = false)

Mechanically regenerate `.claude-plugin/marketplace.json` from `Project.toml`
and the sorted skill directories under `skills/`, preserving existing plugin
descriptions and categories while keeping all bundle and per-skill `strict:
false` entries deterministic.

# Arguments
- `root::AbstractString`: Repository root directory. Defaults to `pkgdir(EpiAwareSkills)`.
- `check::Bool`: When `true`, verify parity without modifying `.claude-plugin/marketplace.json`. Defaults to `false`.

# Returns
- `NamedTuple`: `(ok::Bool, changed::Bool, path::String, skills::Vector{String})`.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           write(joinpath(dir, "Project.toml"), "name = \"Demo\"\nversion = \"0.1.0\"\n")
           mkpath(joinpath(dir, "skills", "demo"))
           write(
               joinpath(dir, "skills", "demo", "SKILL.md"),
               "---\nname: demo\ndescription: Demo skill.\n---\n\n# Demo\n",
           )
           res = sync_skill_manifests(dir)
           res.ok && res.skills == ["demo"]
       end
true
```

## `verify_sha256sums`

    verify_sha256sums(sums_file::AbstractString) -> Vector{String}

Verify every entry in `sums_file` against files relative to `dirname(sums_file)`.

# Arguments
- `sums_file::AbstractString`: Path to a `SHA256SUMS` checksum manifest.

# Returns
- `Vector{String}`: Error messages for any missing, malformed, or mismatched entries (empty when all checksums pass).

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           write(joinpath(dir, "sample.csv"), "id,x\n1,2.0\n")
           sums = write_sha256sums(dir)
           isempty(verify_sha256sums(sums))
       end
true
```

## `write_sha256sums`

    write_sha256sums(fixtures_dir::AbstractString) -> String

Compute SHA-256 checksums for every file under `fixtures_dir` (excluding
`SHA256SUMS` itself) and write a deterministic `SHA256SUMS` manifest compatible
with `shasum -a 256 -c SHA256SUMS`.

# Arguments
- `fixtures_dir::AbstractString`: Path to the fixture directory to checksum.

# Returns
- `String`: Path to the written `SHA256SUMS` file.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           write(joinpath(dir, "sample.csv"), "id,x\n1,2.0\n")
           isfile(write_sha256sums(dir))
       end
true
```
