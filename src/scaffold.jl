const _DEFAULT_MP_SCHEMA = "https://anthropic.com/claude-code/marketplace.schema.json"
const _DEFAULT_MP_NAME = "epiaware-skills"
const _DEFAULT_MP_DESC =
    "Method- and tool-neutral agent skills for epidemiological modelling from EpiAware"
const _DEFAULT_MP_OWNER_NAME = "EpiAware"
const _DEFAULT_MP_OWNER_EMAIL = "contact@samabbott.co.uk"
const _DEFAULT_BUNDLE_DESC =
    "Full EpiAware skill bundle covering all shipped epidemiological modelling and workflow skills"
const _DEFAULT_AUTHOR_NAME = "EpiAware"
const _DEFAULT_AUTHOR_URL = "https://epiaware.org"

function _write_json_value(io::IO, val, level::Int)
    if val isa AbstractVector{<:Pair}
        if isempty(val)
            print(io, "{}")
            return nothing
        end
        println(io, "{")
        pad = repeat("  ", level + 1)
        for (idx, (k, v)) in enumerate(val)
            print(io, pad, JSON.json(string(k)), ": ")
            _write_json_value(io, v, level + 1)
            println(io, idx < length(val) ? "," : "")
        end
        print(io, repeat("  ", level), "}")
    elseif val isa AbstractVector
        if isempty(val)
            print(io, "[]")
            return nothing
        end
        println(io, "[")
        pad = repeat("  ", level + 1)
        for (idx, item) in enumerate(val)
            print(io, pad)
            _write_json_value(io, item, level + 1)
            println(io, idx < length(val) ? "," : "")
        end
        print(io, repeat("  ", level), "]")
    elseif val isa AbstractString
        print(io, JSON.json(String(val)))
    elseif val isa Bool
        print(io, val ? "true" : "false")
    elseif val === nothing
        print(io, "null")
    else
        print(io, JSON.json(val))
    end
    return nothing
end

function _render_ordered_json(obj::Vector{Pair{String, Any}})::String
    io = IOBuffer()
    _write_json_value(io, obj, 0)
    println(io)
    return String(take!(io))
end

function _read_top_level_project_version(root::AbstractString)::Union{Nothing, String}
    proj_path = joinpath(root, "Project.toml")
    isfile(proj_path) || return nothing
    for raw_line in eachline(proj_path)
        line = strip(raw_line)
        isempty(line) && continue
        startswith(line, '#') && continue
        startswith(line, '[') && break
        m = match(
            r"^version\s*=\s*(?:\"([^\"]+)\"|'([^']+)')\s*(?:#.*)?$",
            line,
        )
        if m !== nothing
            v1 = _capture_string(m, 1)
            return isempty(v1) ? _capture_string(m, 2) : v1
        end
    end
    return nothing
end

function _discover_valid_skills(root::AbstractString)::Vector{String}
    skills_dir = joinpath(root, "skills")
    isdir(skills_dir) || return String[]
    found = String[]
    for entry in sort(readdir(skills_dir))
        startswith(entry, ".") && continue
        isfile(joinpath(skills_dir, entry, "SKILL.md")) && push!(found, entry)
    end
    return found
end

function _string_field(obj, key::AbstractString, default::String)::String
    if obj isa AbstractDict && haskey(obj, key) && obj[key] isa AbstractString
        s = strip(String(obj[key]))
        isempty(s) || return String(s)
    end
    return default
end

function _first_sentence(text::AbstractString)::String
    s = strip(String(text))
    isempty(s) && return ""
    m = match(r"^(.+?[.!?])(?:\s|$)", s)
    return m === nothing ? s : _capture_string(m, 1)
end

function _skill_frontmatter_description(root::AbstractString, skill::AbstractString)::String
    path = joinpath(root, "skills", skill, "SKILL.md")
    isfile(path) || return "Agent skill for $skill."
    fm = _parse_frontmatter(read(path, String))
    fm === nothing && return "Agent skill for $skill."
    desc = _first_sentence(get(fm, "description", ""))
    return isempty(desc) ? "Agent skill for $skill." : desc
end

function _default_skill_category(skill::AbstractString)::String
    if occursin("workflow", skill) || occursin("contributing", skill) ||
            occursin("helper", skill)
        return "development"
    end
    return "research"
end

function _author_pairs(existing_entry)::Vector{Pair{String, Any}}
    author = existing_entry isa AbstractDict ? get(existing_entry, "author", nothing) : nothing
    return Pair{String, Any}[
        "name" => _string_field(author, "name", _DEFAULT_AUTHOR_NAME),
        "url" => _string_field(author, "url", _DEFAULT_AUTHOR_URL),
    ]
end

function _render_marketplace_json(root::AbstractString)::Tuple{String, Vector{String}}
    skills = _discover_valid_skills(root)
    mp_path = joinpath(root, ".claude-plugin", "marketplace.json")
    existing = if isfile(mp_path)
        try
            parsed = JSON.parse(read(mp_path, String))
            parsed isa AbstractDict ? parsed : nothing
        catch
            nothing
        end
    else
        nothing
    end

    existing_plugins = Dict{String, Any}()
    if existing !== nothing
        raw_plugins = get(existing, "plugins", Any[])
        if raw_plugins isa AbstractVector
            for p in raw_plugins
                if p isa AbstractDict && haskey(p, "name") && p["name"] isa AbstractString
                    existing_plugins[String(p["name"])] = p
                end
            end
        end
    end

    proj_ver = _read_top_level_project_version(root)
    version = proj_ver !== nothing ? proj_ver : _string_field(existing, "version", "0.1.0")
    owner_raw = existing isa AbstractDict ? get(existing, "owner", nothing) : nothing
    owner = Pair{String, Any}[
        "name" => _string_field(owner_raw, "name", _DEFAULT_MP_OWNER_NAME),
        "email" => _string_field(owner_raw, "email", _DEFAULT_MP_OWNER_EMAIL),
    ]

    bundle_existing = get(existing_plugins, _DEFAULT_MP_NAME, nothing)
    bundle_skills = String["./skills/$s" for s in skills]
    plugins_out = Vector{Vector{Pair{String, Any}}}()
    push!(
        plugins_out,
        Pair{String, Any}[
            "name" => _DEFAULT_MP_NAME,
            "version" => version,
            "description" => _string_field(
                bundle_existing, "description", _DEFAULT_BUNDLE_DESC
            ),
            "author" => _author_pairs(bundle_existing),
            "source" => "./",
            "strict" => false,
            "skills" => bundle_skills,
            "category" => _string_field(bundle_existing, "category", "research"),
        ],
    )

    for skill in skills
        entry_existing = get(existing_plugins, skill, nothing)
        desc = _string_field(
            entry_existing, "description", _skill_frontmatter_description(root, skill)
        )
        cat = _string_field(
            entry_existing, "category", _default_skill_category(skill)
        )
        push!(
            plugins_out,
            Pair{String, Any}[
                "name" => skill,
                "version" => version,
                "description" => desc,
                "author" => _author_pairs(entry_existing),
                "source" => "./",
                "strict" => false,
                "skills" => String["./skills/$skill"],
                "category" => cat,
            ],
        )
    end

    root_obj = Pair{String, Any}[
        "\$schema" => _string_field(existing, "\$schema", _DEFAULT_MP_SCHEMA),
        "name" => _string_field(existing, "name", _DEFAULT_MP_NAME),
        "version" => version,
        "description" => _string_field(existing, "description", _DEFAULT_MP_DESC),
        "owner" => owner,
        "plugins" => plugins_out,
    ]
    return _render_ordered_json(root_obj), skills
end

"""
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
```julia
mktempdir() do dir
    write(joinpath(dir, "Project.toml"), "name = \\"Demo\\"\\nversion = \\"0.1.0\\"\\n")
    mkpath(joinpath(dir, "skills", "demo"))
    write(
        joinpath(dir, "skills", "demo", "SKILL.md"),
        "---\\nname: demo\\ndescription: Demo skill.\\n---\\n\\n# Demo\\n",
    )
    res = sync_skill_manifests(dir)
    res.ok && res.skills == ["demo"]
end
```
"""
function sync_skill_manifests(
        root::AbstractString = something(pkgdir(EpiAwareSkills), pwd());
        check::Bool = false,
    )
    rendered, skills = _render_marketplace_json(root)
    mp_path = joinpath(root, ".claude-plugin", "marketplace.json")
    current = isfile(mp_path) ? replace(read(mp_path, String), "\r\n" => "\n") : nothing
    in_sync = current == rendered
    if check
        return (
            ok = in_sync,
            changed = false,
            path = mp_path,
            skills = skills,
        )
    end
    if !in_sync
        mkpath(dirname(mp_path))
        write(mp_path, rendered)
    end
    return (
        ok = true,
        changed = !in_sync,
        path = mp_path,
        skills = skills,
    )
end

function _check_marketplace_sync(
        root::AbstractString,
        parsed_manifests::Dict{String, Any},
        checked_skills::Vector{String},
        errors::Vector{String},
    )
    isempty(checked_skills) && return nothing
    mp_key = joinpath(".claude-plugin", "marketplace.json")
    haskey(parsed_manifests, mp_key) || return nothing
    mp = parsed_manifests[mp_key]
    (mp isa AbstractDict && haskey(mp, "plugins")) || return nothing
    chk = sync_skill_manifests(root; check = true)
    if !chk.ok
        push!(
            errors,
            "Stale or non-canonical .claude-plugin/marketplace.json; run EpiAwareSkills.sync_skill_manifests() to regenerate",
        )
    end
    return nothing
end

function _title_from_slug(name::AbstractString)::String
    parts = String[uppercasefirst(String(p)) for p in split(String(name), '-')]
    return join(parts, ' ')
end

function _render_domain_skill_md(
        root::AbstractString,
        name::String,
        title::String,
        description::Union{Nothing, AbstractString},
    )::String
    tmpl_local = joinpath(root, "templates", "domain-skill", "SKILL.md.tmpl")
    pkg_root = pkgdir(EpiAwareSkills)
    tmpl_pkg = pkg_root === nothing ? "" :
        joinpath(pkg_root, "templates", "domain-skill", "SKILL.md.tmpl")
    tmpl_path = isfile(tmpl_local) ? tmpl_local : tmpl_pkg
    domain_phrase = lowercase(title)
    default_desc =
        "Guides method- and tool-neutral $domain_phrase modelling from data audit through canonical verification, diagnostics, and checklist reporting. Use when the user wants to estimate, validate, or report $domain_phrase quantities in any language or inference method. Do not use for unrelated epidemiological modelling domains."
    desc_text = description === nothing ? default_desc : strip(String(description))
    if isfile(tmpl_path)
        raw = read(tmpl_path, String)
        out = replace(
            raw,
            "<domain-slug>" => name,
            "<Domain Title>" => title,
            "<domain>" => name,
            "<adjacent-domain-1>" => "unrelated delay estimation",
            "<adjacent-domain-2>" => "standalone forecast scoring",
        )
        if description !== nothing
            out = replace(
                out,
                r"(?ms)^description: >-\n.*?\n(?=license:)" =>
                    "description: >-\n  $desc_text\n",
            )
        end
        return endswith(out, "\n") ? out : out * "\n"
    end
    return """
    ---
    name: $name
    description: >-
      $desc_text
    license: MIT
    ---

    # $title

    Follow stages 1 to 5 in order and append each exit gate to `$name-analysis-log.md` in the user's project before reading the next stage.
    Read only one reference file at a time.

    ## Sequential Stages

    - Stage 1 (start here): [references/01-scope-and-audit.md](references/01-scope-and-audit.md)
    - Stage 2 (after Stage 1 log entry): [references/02-specification-and-scaling.md](references/02-specification-and-scaling.md)
    - Stage 3 (after Stage 2 log entry): [references/03-verify-canonical.md](references/03-verify-canonical.md)
    - Stage 4 (after Stage 3 commit-before-reveal pass): [references/04-fit-and-diagnose.md](references/04-fit-and-diagnose.md)
    - Stage 5 (after Stage 4 diagnostics and PPCs): [references/05-report-and-handoff.md](references/05-report-and-handoff.md)

    ## On-Demand References

    - Domain checklist: [references/$name-checklist.md](references/$name-checklist.md) (read during Stages 1 and 5)

    ## Fast-Entry Rule

    If the user asks only to verify existing code (Stage 3) or audit reporting (Stage 5), record the Stage 1 and 2 regime prerequisites in `$name-analysis-log.md` first.
    Never inspect `assets/fixtures/reference/tier2/` before committing blind estimates to `$name-analysis-log.md`.
    """
end

function _domain_reference_files(name::String, title::String)::Vector{Pair{String, String}}
    return Pair{String, String}[
        "01-scope-and-audit.md" => """
            # Stage 1: Scope and Data Audit

            Define the target estimand and audit the input data before writing model code.
            Record resolution, ascertainment structure, missingness, and active bias regimes in `$name-analysis-log.md`.
            Stop and confirm ambiguities with the user before opening Stage 2.
            """,
        "02-specification-and-scaling.md" => """
            # Stage 2: Specification, Scaling, and Fixture Plan

            Separate the latent epidemiological process from the observation model.
            Declare candidate model families, parameterisation, priors, and scaling behaviour across data sizes.
            List applicable canonical fixtures and record regime justifications for any skipped fixtures in `$name-analysis-log.md`.
            Point users who opt into EpiAware Julia tools to the standalone `epiaware-packages` skill.
            """,
        "03-verify-canonical.md" => """
            # Stage 3: Canonical Verification

            Verify SHA-256 checksums for the fixture tree before running verification tests.
            Run deterministic Tier 1 likelihood and algebra checks on off-truth parameter points first.
            Commit blind Tier 2 estimates to `$name-analysis-log.md` before inspecting `assets/fixtures/reference/tier2/`.
            """,
        "04-fit-and-diagnose.md" => """
            # Stage 4: Fitting, Diagnostics, and Criticism

            Run prior-predictive checks, convergence diagnostics, and observed-scale posterior predictive checks on the user data.
            Compare candidate models on equal footing and document scaling behaviour at real data size.
            Record diagnostic outcomes and fallback decisions in `$name-analysis-log.md`.
            """,
        "05-report-and-handoff.md" => """
            # Stage 5: Reporting and Handoff

            Complete the domain checklist honestly using pass, partial, and fail markers.
            Summarise numerical estimates, uncertainty intervals, limitations, and downstream handoff artefacts.
            Record the final checklist and exported paths in `$name-analysis-log.md`.
            """,
        "$name-checklist.md" => """
            # $title Checklist

            Track every required modelling check across Stages 1 to 5.

            | # | Item | Status | Location | Note |
            |---|---|---|---|---|
            | 1 | Estimand and data regime audited | 🟡 | `$name-analysis-log.md` | Complete in Stage 1 |
            | 2 | Process and observation models separated | 🟡 | `$name-analysis-log.md` | Complete in Stage 2 |
            | 3 | Canonical Tier 1 and blind Tier 2 checks passed | 🟡 | `$name-analysis-log.md` | Complete in Stage 3 |
            | 4 | Convergence and observed-scale PPCs verified | 🟡 | `$name-analysis-log.md` | Complete in Stage 4 |
            | 5 | Limitations and handoff artefacts reported | 🟡 | `$name-analysis-log.md` | Complete in Stage 5 |
            """,
    ]
end

function _render_tooling_skill_md(
        name::String,
        title::String,
        description::Union{Nothing, AbstractString},
    )::String
    domain_phrase = lowercase(title)
    default_desc =
        "Guides $domain_phrase workflows and signposting for EpiAware users and contributors. Use only when the user explicitly requests $domain_phrase guidance. Do not use for standalone epidemiological modelling."
    desc_text = description === nothing ? default_desc : strip(String(description))
    return """
    ---
    name: $name
    description: >-
      $desc_text
    license: MIT
    ---

    # $title

    Use this skill only when the user requests $domain_phrase guidance.
    Read one reference file at a time.

    ## References

    - Overview and workflow: [references/01-overview.md](references/01-overview.md)
    """
end

function _render_skill_test_stub(name::String, slug::String)::String
    return """
    @testitem "$name skill structure" tags = [:skills] begin
        using EpiAwareSkills: EpiAwareSkills
        using Test: @test

        root = pkgdir(EpiAwareSkills)
        skill_dir = joinpath(root, "skills", "$name")
        @test isfile(joinpath(skill_dir, "SKILL.md"))
        @test isdir(joinpath(skill_dir, "references"))
    end
    """
end

function _render_skill_doc_page(name::String, title::String, kind::Symbol)::String
    domain_phrase = lowercase(title)
    if kind === :tooling
        return """
        # [$title](@id skill-$name)

        The `$name` skill provides focused guidance for $domain_phrase tasks in the EpiAware ecosystem.
        It stays opt-in and points to canonical upstream documentation rather than mirroring API tables.
        """
    end
    return """
    # [$title](@id skill-$name)

    The `$name` skill guides method- and tool-neutral $domain_phrase modelling across data auditing, verification, diagnostics, and reporting.
    It keeps estimand definitions and verification checks consistent across languages and inference tools.

    ## Methodological Grounding

    The workflow follows the five-stage progressive-disclosure template from data audit to honest checklist reporting.

    - **Stage 1 (Scope and data audit)** defines the target estimand, data resolution, and active bias regime.
    - **Stage 2 (Specification and scaling)** separates process and observation models, checks scaling, and lists required fixtures.
    - **Stage 3 (Canonical verification)** runs Tier 1 deterministic checks and commit-before-reveal Tier 2 recovery checks.
    - **Stage 4 (Fitting and criticism)** runs prior-predictive checks, convergence diagnostics, and observed-scale PPCs.
    - **Stage 5 (Reporting and handoff)** completes the honest checklist and exports downstream handoff artefacts.

    ## Optional EpiAware Packages

    When a user opts into EpiAware Julia tools for implementation or cross-checking, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
    """
end

"""
    scaffold_skill(name::AbstractString; kind::Symbol = :domain, root::AbstractString = pkgdir(EpiAwareSkills), description::Union{Nothing, AbstractString} = nothing, force::Bool = false)

Create a new skill skeleton under `skills/<name>/` (with `SKILL.md` and
`references/`), a `@testitem` stub at `test/skills/test_<slug>.jl`, and a
documentation page at `docs/src/skills/<name>.md`.

Run [`sync_skill_manifests`](@ref) afterwards to regenerate
`.claude-plugin/marketplace.json` deterministically.

# Arguments
- `name::AbstractString`: Lowercase kebab-case skill name (up to 64 characters, e.g. `"serology-analysis"`).
- `kind::Symbol`: Skill layout kind, either `:domain` (five-stage modelling template) or `:tooling` (lightweight workflow skill). Defaults to `:domain`.
- `root::AbstractString`: Repository root directory. Defaults to `pkgdir(EpiAwareSkills)`.
- `description::Union{Nothing, AbstractString}`: Optional frontmatter description override. Defaults to `nothing`.
- `force::Bool`: Overwrite an existing `skills/<name>/SKILL.md` when `true`. Defaults to `false`.

# Returns
- `NamedTuple`: `(skill::String, kind::Symbol, created::Vector{String})`.

# Examples
```julia
mktempdir() do dir
    res = scaffold_skill("demo-domain"; root = dir)
    res.skill == "demo-domain" && isfile(joinpath(dir, "skills", "demo-domain", "SKILL.md"))
end
```
"""
function scaffold_skill(
        name::AbstractString;
        kind::Symbol = :domain,
        root::AbstractString = something(pkgdir(EpiAwareSkills), pwd()),
        description::Union{Nothing, AbstractString} = nothing,
        force::Bool = false,
    )
    skill = String(name)
    if isempty(skill) || length(skill) > 64 || !occursin(r"^[a-z0-9]+(?:-[a-z0-9]+)*$", skill)
        throw(
            ArgumentError(
                "Invalid skill name '$skill': must be lowercase kebab-case up to 64 characters",
            ),
        )
    end
    if !(kind in (:domain, :tooling))
        throw(
            ArgumentError(
                "Invalid skill kind ':$kind': expected :domain or :tooling",
            ),
        )
    end

    skill_dir = joinpath(root, "skills", skill)
    skill_md = joinpath(skill_dir, "SKILL.md")
    if isfile(skill_md) && !force
        throw(
            ArgumentError(
                "Skill '$skill' already exists at $skill_md (pass force = true to overwrite)",
            ),
        )
    end

    title = _title_from_slug(skill)
    slug = replace(skill, '-' => '_')
    created = String[]

    refs_dir = joinpath(skill_dir, "references")
    mkpath(refs_dir)
    if kind === :domain
        write(skill_md, _render_domain_skill_md(root, skill, title, description))
        push!(created, skill_md)
        for (fname, content) in _domain_reference_files(skill, title)
            p = joinpath(refs_dir, fname)
            write(p, content)
            push!(created, p)
        end
    else
        write(skill_md, _render_tooling_skill_md(skill, title, description))
        push!(created, skill_md)
        overview_path = joinpath(refs_dir, "01-overview.md")
        write(
            overview_path,
            """
            # $title Overview

            Document the focused workflow steps and signposts for `$skill` here.
            Keep instructions concise and point to upstream documentation instead of duplicating tables.
            """,
        )
        push!(created, overview_path)
    end

    test_path = joinpath(root, "test", "skills", "test_$slug.jl")
    mkpath(dirname(test_path))
    if !isfile(test_path) || force
        write(test_path, _render_skill_test_stub(skill, slug))
        push!(created, test_path)
    end

    doc_path = joinpath(root, "docs", "src", "skills", "$skill.md")
    mkpath(dirname(doc_path))
    if !isfile(doc_path) || force
        write(doc_path, _render_skill_doc_page(skill, title, kind))
        push!(created, doc_path)
    end

    return (skill = skill, kind = kind, created = created)
end
