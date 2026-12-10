"""
    EpiAwareSkills

Maintainer and CI tooling for the `EpiAware/skills` repository, providing
deterministic fixture generators, SHA-256 verification helpers, and skill
repository linters.

# Examples
```julia
using EpiAwareSkills

lint_skills_repo().ok
```
"""
module EpiAwareSkills

using DocStringExtensions: DocStringExtensions, @template, DOCSTRING, EXPORTS,
    IMPORTS, TYPEDEF, TYPEDFIELDS, TYPEDSIGNATURES
using JSON: JSON
using Printf: @printf
using SHA: sha256

include("docstrings.jl")

export FIXTURE_SCHEMA_VERSION, lint_skills_repo, scaffold_skill, sync_skill_manifests,
    verify_sha256sums, write_sha256sums

"""
    FIXTURE_SCHEMA_VERSION

Current fixture JSON schema version stamped on every skill fixture
`data/manifest.json`, `reference/tier1/*.json`, and `reference/tier2/*.json`.

# Examples
```julia
using EpiAwareSkills

FIXTURE_SCHEMA_VERSION == "1.0"
```
"""
const FIXTURE_SCHEMA_VERSION = "1.0"

const _SUPPORTED_FIXTURE_SCHEMA_VERSIONS = (FIXTURE_SCHEMA_VERSION,)

# Matches EpiAwarePackageTools.BANNED_README_WORDS (stem-matched).
const _BANNED_PROSE_WORDS = (
    "comprehensive",
    "cornerstone",
    "current approaches",
    "facilitate",
    "foster",
    "framework",
    "harness",
    "landscape",
    "leverage",
    "multifaceted",
    "novel",
    "nuanced",
    "overarching",
    "pivotal",
    "practitioner",
    "robust",
    "streamline",
    "synergy",
    "utilise",
    "utilize",
)

const _BANNED_WORD_PATTERNS = Dict{String, String}(
    "novel" => "novel(?:s|ly|ty|ties)?",
    "synergy" => "synerg(?:y|ies|i[sz]e[sd]?|i[sz]ing|istic(?:ally)?)",
    "current approaches" => "current\\s+approach(?:es)?",
)

const _US_SPELLING_WORDS = (
    "analyze",
    "analyzed",
    "analyzing",
    "anonymize",
    "anonymized",
    "artifact",
    "artifacts",
    "behavior",
    "behaviors",
    "categorize",
    "categorized",
    "center",
    "centered",
    "centering",
    "characterize",
    "characterized",
    "favor",
    "favors",
    "favored",
    "generalize",
    "generalized",
    "maximize",
    "maximized",
    "minimize",
    "minimized",
    "modeled",
    "modeling",
    "normalize",
    "normalized",
    "normalizing",
    "normalization",
    "optimize",
    "optimized",
    "optimizing",
    "parameterization",
    "parameterize",
    "parameterized",
    "prioritize",
    "prioritized",
    "regularize",
    "regularized",
    "stabilize",
    "stabilized",
    "standardize",
    "standardized",
    "summarize",
    "summarized",
    "summarizing",
    "visualization",
    "visualize",
    "visualized",
    "visualizing",
)

const _MAX_SENTENCE_WORDS = 40
const _MAX_ROUTER_LINES = 50
const _MAX_L1_CHARS = 650

const _FORBIDDEN_FRONTMATTER_KEYS = (
    "disable-model-invocation",
    "user-invocable",
)

const _PORTABLE_FRONTMATTER_KEYS = (
    "name",
    "description",
    "license",
    "compatibility",
    "metadata",
    "allowed-tools",
)

const _FORBIDDEN_DATA_KEYS = (
    "true_params",
    "true_summary",
    "true_rt",
    "true_counts",
    "mle_summary",
    "reference_mle",
)

const _SKIP_DIRS = (".git", "worktrees", "node_modules", "build")

function _json_escape(s::AbstractString)::String
    io = IOBuffer()
    write(io, '"')
    for c in s
        if c == '"'
            write(io, "\\\"")
        elseif c == '\\'
            write(io, "\\\\")
        elseif c == '\n'
            write(io, "\\n")
        elseif c == '\r'
            write(io, "\\r")
        elseif c == '\t'
            write(io, "\\t")
        else
            write(io, c)
        end
    end
    write(io, '"')
    return String(take!(io))
end

function _write_json(io::IO, val, indent::Int = 0)::Nothing
    pad = " "^indent
    if val === nothing
        write(io, "null")
    elseif val isa Bool
        write(io, val ? "true" : "false")
    elseif val isa Integer
        print(io, val)
    elseif val isa AbstractFloat
        if isnan(val) || isinf(val)
            write(io, "null")
        else
            @printf(io, "%.14g", Float64(val))
        end
    elseif val isa AbstractString || val isa Symbol
        write(io, _json_escape(string(val)))
    elseif val isa AbstractVector || val isa Tuple
        if isempty(val)
            write(io, "[]")
        elseif all(
                x -> x isa Number || x isa AbstractString || x isa Bool || x === nothing,
                val,
            ) && length(val) <= 8
            write(io, "[")
            for (i, item) in enumerate(val)
                i > 1 && write(io, ", ")
                _write_json(io, item, indent)
            end
            write(io, "]")
        else
            write(io, "[\n")
            for (i, item) in enumerate(val)
                write(io, " "^(indent + 2))
                _write_json(io, item, indent + 2)
                i < length(val) && write(io, ",")
                write(io, "\n")
            end
            write(io, pad, "]")
        end
    elseif val isa NamedTuple
        ks = keys(val)
        if isempty(ks)
            write(io, "{}")
        else
            write(io, "{\n")
            for (i, k) in enumerate(ks)
                write(io, " "^(indent + 2), _json_escape(string(k)), ": ")
                _write_json(io, getproperty(val, k), indent + 2)
                i < length(ks) && write(io, ",")
                write(io, "\n")
            end
            write(io, pad, "}")
        end
    elseif val isa AbstractDict
        ks = sort!(collect(keys(val)); by = string)
        if isempty(ks)
            write(io, "{}")
        else
            write(io, "{\n")
            for (i, k) in enumerate(ks)
                write(io, " "^(indent + 2), _json_escape(string(k)), ": ")
                _write_json(io, val[k], indent + 2)
                i < length(ks) && write(io, ",")
                write(io, "\n")
            end
            write(io, pad, "}")
        end
    else
        error("Unsupported JSON value type: $(typeof(val))")
    end
    return nothing
end

function _save_json(path::AbstractString, obj)::String
    mkpath(dirname(path))
    open(path, "w") do io
        _write_json(io, obj, 0)
        write(io, "\n")
    end
    return String(path)
end

function _check_skill_reference_links(
        sdir::AbstractString,
        entry::AbstractString,
        skill_text::AbstractString,
        errors::Vector{String},
    )::Nothing
    refs_dir = joinpath(sdir, "references")
    isdir(refs_dir) || return nothing

    linked_refs = Set{String}()
    in_fence = false
    for (lineno, line) in enumerate(split(skill_text, '\n'))
        if startswith(lstrip(line), "```")
            in_fence = !in_fence
            continue
        end
        in_fence && continue
        for m in eachmatch(r"\[[^\]]+\]\(([^)]+)\)", line)
            raw = strip(_capture_string(m, 1))
            isempty(raw) && continue
            target = first(split(raw, '#'))
            if occursin('\\', target) && startswith(replace(target, '\\' => '/'), "references/")
                push!(
                    errors,
                    "Use POSIX '/' separator (no backslash) in skills/$entry/SKILL.md:$lineno -> $raw",
                )
                continue
            end
            if startswith(target, "references/")
                if count(==('/'), target) != 1
                    push!(
                        errors,
                        "Reference link must be one level deep in skills/$entry/SKILL.md:$lineno -> $raw",
                    )
                else
                    push!(linked_refs, target)
                end
            end
        end
    end

    for (dir, dirs, filenames) in walkdir(refs_dir)
        filter!(d -> !(d in _SKIP_DIRS), dirs)
        sort!(dirs)
        for fname in sort(filenames)
            endswith(fname, ".md") || continue
            rel = replace(relpath(joinpath(dir, fname), sdir), '\\' => '/')
            if count(==('/'), rel) != 1
                push!(
                    errors,
                    "Reference markdown must be one level deep under references/: skills/$entry/$rel",
                )
            elseif !(rel in linked_refs)
                push!(
                    errors,
                    "Reference file not linked from skills/$entry/SKILL.md: skills/$entry/$rel",
                )
            end
        end
    end
    return nothing
end

function _capture_string(m::RegexMatch, idx::Int)::String
    val = m.captures[idx]
    return val === nothing ? "" : String(val)
end

function _banned_word_regex(word::AbstractString)::Regex
    key = lowercase(String(strip(word)))
    body = get(_BANNED_WORD_PATTERNS, key, nothing)
    if body === nothing
        parts = split(key)
        escaped = String[replace(String(p), r"([.^$*+?()[\]{}|\\])" => s"\\\1") for p in parts]
        escaped[end] = replace(escaped[end], r"e$" => "")
        body = join(escaped, "\\s+") * "[a-z]*"
    end
    return Regex("\\b" * body * "\\b", "i")
end

function _scrub_markup(line::AbstractString)::String
    text = replace(line, r"`[^`]*`" => " ")
    text = replace(text, r"!\[[^\]]*\]\([^)]*\)" => " ")
    text = replace(text, r"\[([^\]]*)\]\([^)]*\)" => s"\1")
    text = replace(text, r"<[^>]*>" => " ")
    text = replace(text, r"https?://\S+" => " ")
    return String(text)
end

function _mask_abbreviations(text::AbstractString)::String
    masked = replace(
        text,
        r"\b(?:e\.g|i\.e|et\s+al|Fig|Figs|Eq|Eqs|Sec|Secs|Table|Tables|vs|cf|No|Dr|Mr|Ms|Prof)\."i => "ABBR",
    )
    return String(masked)
end

function _walk_files(root::AbstractString)::Vector{String}
    files = String[]
    for (dir, dirs, filenames) in walkdir(root)
        filter!(d -> !(d in _SKIP_DIRS), dirs)
        sort!(dirs)
        for name in sort(filenames)
            push!(files, joinpath(dir, name))
        end
    end
    return files
end

function _parse_frontmatter(text::AbstractString)::Union{Nothing, Dict{String, String}}
    lines = split(text, '\n')
    isempty(lines) && return nothing
    strip(lines[1]) == "---" || return nothing
    end_idx = findfirst(i -> strip(lines[i]) == "---", 2:length(lines))
    end_idx === nothing && return nothing
    fm_lines = lines[2:end_idx]
    kv = Dict{String, String}()
    current_key = ""
    for line in fm_lines
        m = match(r"^([A-Za-z0-9_-]+)\s*:\s*(.*)$", line)
        if m !== nothing
            current_key = _capture_string(m, 1)
            val = strip(_capture_string(m, 2))
            if val in (">", ">-", "|", "|-")
                kv[current_key] = ""
            else
                kv[current_key] = strip(val, ['"', '\''])
            end
        elseif !isempty(current_key) && startswith(line, " ")
            chunk = strip(line)
            prev = get(kv, current_key, "")
            kv[current_key] = isempty(prev) ? chunk : string(prev, " ", chunk)
        end
    end
    return kv
end

function _is_fixture_schema_json(rel_posix::AbstractString)::Bool
    return rel_posix == "assets/fixtures/data/manifest.json" ||
        (
        startswith(rel_posix, "assets/fixtures/reference/tier1/") &&
            endswith(rel_posix, ".json")
    ) ||
        (
        startswith(rel_posix, "assets/fixtures/reference/tier2/") &&
            endswith(rel_posix, ".json")
    )
end

function _contains_forbidden_keys(obj, keys_set)::Vector{String}
    found = String[]
    if obj isa AbstractDict
        for (k, v) in obj
            ks = string(k)
            if ks in keys_set
                push!(found, ks)
            end
            append!(found, _contains_forbidden_keys(v, keys_set))
        end
    elseif obj isa AbstractVector
        for item in obj
            append!(found, _contains_forbidden_keys(item, keys_set))
        end
    end
    return found
end

function _check_markdown_links(
        file::AbstractString,
        errors::Vector{String};
        skill_root::Union{Nothing, AbstractString} = nothing,
    )
    text = read(file, String)
    in_fence = false
    dir = dirname(file)
    norm_skill = skill_root === nothing ? nothing :
        rstrip(replace(normpath(abspath(skill_root)), '\\' => '/'), '/')
    for (lineno, line) in enumerate(split(text, '\n'))
        if startswith(lstrip(line), "```")
            in_fence = !in_fence
            continue
        end
        in_fence && continue
        for m in eachmatch(r"\[[^\]]+\]\(([^)]+)\)", line)
            raw = strip(_capture_string(m, 1))
            isempty(raw) && continue
            (
                startswith(raw, "http://") ||
                    startswith(raw, "https://") ||
                    startswith(raw, "mailto:") ||
                    startswith(raw, "#") ||
                    startswith(raw, "file://") ||
                    startswith(raw, "@")
            ) && continue
            target = first(split(raw, '#'))
            isempty(target) && continue
            resolved = normpath(abspath(joinpath(dir, target)))
            resolved_posix = replace(resolved, '\\' => '/')
            if !ispath(resolved)
                push!(
                    errors,
                    "Broken relative link in $file:$lineno -> $raw",
                )
            elseif norm_skill !== nothing &&
                    !(resolved_posix == norm_skill || startswith(resolved_posix, norm_skill * "/"))
                push!(
                    errors,
                    "Relative link leaves skill directory in $file:$lineno -> $raw",
                )
            end
        end
    end
    return nothing
end

function _check_prose(file::AbstractString, errors::Vector{String})
    text = read(file, String)
    lines = split(text, '\n')
    in_fence = false
    in_frontmatter = false
    blank_run = 0
    for (lineno, raw) in enumerate(lines)
        line = String(raw)
        if endswith(line, " ") || endswith(line, "\t")
            push!(errors, "Trailing whitespace in $file:$lineno")
        end
        if lineno == 1 && strip(line) == "---"
            in_frontmatter = true
            continue
        end
        if in_frontmatter
            if strip(line) == "---"
                in_frontmatter = false
            end
            continue
        end
        if startswith(lstrip(line), "```")
            in_fence = !in_fence
            blank_run = 0
            continue
        end
        in_fence && continue
        stripped = strip(line)
        if isempty(stripped)
            blank_run += 1
            if blank_run >= 2
                push!(errors, "Consecutive blank lines in $file:$lineno")
            end
            continue
        end
        blank_run = 0
        # Skip markdown tables, headings, HTML comments, and blockquotes markers.
        startswith(stripped, "|") && continue
        startswith(stripped, "#") && continue
        startswith(stripped, "<!--") && continue

        scrubbed = strip(_scrub_markup(line))
        isempty(scrubbed) && continue

        # Stem-matched EpiAwarePackageTools banned words.
        for word in _BANNED_PROSE_WORDS
            m = match(_banned_word_regex(word), scrubbed)
            if m !== nothing
                push!(
                    errors,
                    "Banned filler word '$(m.match)' (stem '$word') in $file:$lineno",
                )
            end
        end

        # Common US spellings in prose (outside code spans).
        for us_word in _US_SPELLING_WORDS
            if occursin(Regex("\\b$(us_word)\\b", "i"), scrubbed)
                push!(
                    errors,
                    "US spelling '$us_word' in $file:$lineno (use UK English)",
                )
            end
        end

        # One sentence per line and <= 40 words per sentence.
        plain = replace(scrubbed, r"^\s*(?:[-*+]|\d+\.)\s+" => "")
        masked = _mask_abbreviations(plain)
        parts = split(masked, r"(?<=[.!?])\s+(?=[A-Z])")
        if length(parts) > 1
            push!(
                errors,
                "Multiple sentences on one line in $file:$lineno (use one sentence per line)",
            )
        end
        for sent in parts
            nwords = length(split(strip(sent)))
            if nwords > _MAX_SENTENCE_WORDS
                push!(
                    errors,
                    "Sentence exceeds $(_MAX_SENTENCE_WORDS) words ($nwords) in $file:$lineno",
                )
            end
        end
    end
    return nothing
end

function _read_project_version(proj_path::AbstractString)::Union{Nothing, String}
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

function _check_manifest_version_value(
        actual,
        expected::AbstractString,
        label::AbstractString,
        errors::Vector{String},
    )
    if !(actual isa AbstractString) || String(actual) != expected
        push!(
            errors,
            "Version mismatch in $label: got '$actual', expected '$expected' from Project.toml",
        )
    end
    return nothing
end

function _check_manifest_versions(
        root::AbstractString,
        parsed_manifests::Dict{String, Any},
        errors::Vector{String},
    )
    proj_path = joinpath(root, "Project.toml")
    isfile(proj_path) || return nothing
    proj_version = _read_project_version(proj_path)
    if proj_version === nothing
        push!(errors, "Missing top-level version in Project.toml")
        return nothing
    end

    plugin_key = "plugin.json"
    if haskey(parsed_manifests, plugin_key)
        manifest = parsed_manifests[plugin_key]
        if manifest isa AbstractDict && haskey(manifest, "version")
            _check_manifest_version_value(
                manifest["version"], proj_version, plugin_key, errors
            )
        else
            push!(
                errors,
                "Missing version in $plugin_key (expected '$proj_version' from Project.toml)",
            )
        end
    end

    mp_key = joinpath(".claude-plugin", "marketplace.json")
    if haskey(parsed_manifests, mp_key)
        mp = parsed_manifests[mp_key]
        mp_label = ".claude-plugin/marketplace.json"
        if mp isa AbstractDict && haskey(mp, "version")
            _check_manifest_version_value(
                mp["version"], proj_version, mp_label, errors
            )
        else
            push!(
                errors,
                "Missing top-level version in $mp_label (expected '$proj_version' from Project.toml)",
            )
        end
        plugins = mp isa AbstractDict ? get(mp, "plugins", nothing) : nothing
        if plugins isa AbstractVector
            for (idx, entry) in enumerate(plugins)
                entry isa AbstractDict || continue
                haskey(entry, "version") || continue
                entry_name = haskey(entry, "name") ? string(entry["name"]) : "#$idx"
                _check_manifest_version_value(
                    entry["version"],
                    proj_version,
                    "$mp_label plugin '$entry_name'",
                    errors,
                )
            end
        end
    end

    return nothing
end

"""
    write_sha256sums(fixtures_dir::AbstractString) -> String

Compute SHA-256 checksums for every file under `fixtures_dir` (excluding
`SHA256SUMS` itself) and write a deterministic `SHA256SUMS` manifest compatible
with `shasum -a 256 -c SHA256SUMS`.

# Arguments
- `fixtures_dir::AbstractString`: Path to the fixture directory to checksum.

# Returns
- `String`: Path to the written `SHA256SUMS` file.

# Examples
```julia
mktempdir() do dir
    write(joinpath(dir, "sample.csv"), "id,x\\n1,2.0\\n")
    sums = write_sha256sums(dir)
    isfile(sums)
end
```
"""
function write_sha256sums(fixtures_dir::AbstractString)::String
    files = _walk_files(fixtures_dir)
    lines = String[]
    for path in files
        rel = replace(relpath(path, fixtures_dir), '\\' => '/')
        rel == "SHA256SUMS" && continue
        digest = bytes2hex(sha256(read(path)))
        push!(lines, "$digest  $rel")
    end
    sort!(lines)
    out = joinpath(fixtures_dir, "SHA256SUMS")
    write(out, join(lines, '\n') * (isempty(lines) ? "" : "\n"))
    return out
end

"""
    verify_sha256sums(sums_file::AbstractString) -> Vector{String}

Verify every entry in `sums_file` against files relative to `dirname(sums_file)`.

# Arguments
- `sums_file::AbstractString`: Path to a `SHA256SUMS` checksum manifest.

# Returns
- `Vector{String}`: Error messages for any missing, malformed, or mismatched entries (empty when all checksums pass).

# Examples
```julia
mktempdir() do dir
    write(joinpath(dir, "sample.csv"), "id,x\\n1,2.0\\n")
    sums = write_sha256sums(dir)
    isempty(verify_sha256sums(sums))
end
```
"""
function verify_sha256sums(sums_file::AbstractString)::Vector{String}
    errors = String[]
    if !isfile(sums_file)
        push!(errors, "Missing SHA256SUMS file: $sums_file")
        return errors
    end
    base = dirname(sums_file)
    for (lineno, raw_line) in enumerate(eachline(sums_file))
        line = strip(raw_line)
        isempty(line) && continue
        m = match(r"^([0-9a-fA-F]{64})\s+(.+)$", line)
        if m === nothing
            push!(errors, "Malformed SHA256SUMS line $sums_file:$lineno")
            continue
        end
        expected = lowercase(_capture_string(m, 1))
        rel = _capture_string(m, 2)
        target = joinpath(base, rel)
        if !isfile(target)
            push!(errors, "Missing checksummed file: $target")
            continue
        end
        actual = bytes2hex(sha256(read(target)))
        if actual != expected
            push!(
                errors,
                "SHA-256 mismatch for $target (expected $expected, got $actual)",
            )
        end
    end
    return errors
end

"""
    lint_skills_repo(root::AbstractString = pkgdir(EpiAwareSkills))

Run repository-wide validation checks for `EpiAware/skills`, including zero
Python files, zero auto-started MCP configs, valid plugin and fixture JSON
manifests, manifest version parity with `Project.toml`, portable `SKILL.md`
frontmatter, absence of nested `SKILL.md` files, in-skill relative markdown
links, EpiAware prose standards (UK English, stem-matched banned words, one
sentence per line, and 40-word sentence limit), data-vs-reference separation,
and `SHA256SUMS` parity.

# Arguments
- `root::AbstractString`: Repository root directory to lint. Defaults to `pkgdir(EpiAwareSkills)`.

# Returns
- `NamedTuple`: `(ok::Bool, errors::Vector{String}, checked_skills::Vector{String}, l1_footprint::NamedTuple)`.

# Examples
```julia
res = lint_skills_repo()
res.ok
```
"""
function lint_skills_repo(
        root::AbstractString = something(pkgdir(EpiAwareSkills), pwd())
    )
    errors = String[]
    checked_skills = String[]
    l1_per_skill = Dict{String, NamedTuple{(:chars, :approx_tokens, :lines), Tuple{Int, Int, Int}}}()
    all_files = _walk_files(root)

    # 1. Zero Python files and zero auto-started MCP configs in the repository.
    for path in all_files
        lower_path = lowercase(path)
        if endswith(lower_path, ".py")
            push!(errors, "Python file forbidden in repo: $path")
        end
        fname = basename(path)
        if fname == "mcp_config.json" || fname == ".mcp.json"
            push!(
                errors,
                "Auto-started MCP config forbidden (breaks consent gate): $path",
            )
        end
    end

    # 2. Required cross-client manifests must exist and parse as JSON.
    required_manifests = (
        "plugin.json",
        joinpath(".agents", "skills.json"),
        joinpath(".claude-plugin", "marketplace.json"),
    )
    parsed_manifests = Dict{String, Any}()
    for rel in required_manifests
        path = joinpath(root, rel)
        if !isfile(path)
            push!(errors, "Missing required manifest: $rel")
        else
            try
                parsed_manifests[rel] = JSON.parse(read(path, String))
            catch err
                push!(errors, "Invalid JSON in $rel: $err")
            end
        end
    end
    # Root `.claude-plugin/plugin.json` conflicts with `strict: false` per-skill
    # entries in `.claude-plugin/marketplace.json` when Claude Code loads plugins.
    conflicting_plugin_json = joinpath(root, ".claude-plugin", "plugin.json")
    if isfile(conflicting_plugin_json)
        push!(
            errors,
            "Root .claude-plugin/plugin.json conflicts with strict: false per-skill marketplace entries",
        )
    end
    _check_manifest_versions(root, parsed_manifests, errors)

    # 3. Validate markdown templates outside `skills/`.
    templates_dir = joinpath(root, "templates")
    if isdir(templates_dir)
        for path in _walk_files(templates_dir)
            endswith(path, ".md") && _check_prose(path, errors)
        end
    end

    # 4. Validate all skills under `skills/<name>/`.
    skills_dir = joinpath(root, "skills")
    if isdir(skills_dir)
        for entry in sort(readdir(skills_dir))
            startswith(entry, ".") && continue
            sdir = joinpath(skills_dir, entry)
            isdir(sdir) || continue
            push!(checked_skills, entry)

            skill_md = joinpath(sdir, "SKILL.md")
            if !isfile(skill_md)
                push!(errors, "Missing SKILL.md in skills/$entry")
                continue
            end

            text = read(skill_md, String)
            lines = split(chomp(text), '\n')
            n_lines = length(lines)
            if n_lines > _MAX_ROUTER_LINES
                push!(
                    errors,
                    "Router skills/$entry/SKILL.md exceeds $(_MAX_ROUTER_LINES) lines ($n_lines)",
                )
            end

            fm = _parse_frontmatter(text)
            if fm === nothing
                push!(errors, "Missing YAML frontmatter in skills/$entry/SKILL.md")
                l1_per_skill[entry] = (chars = 0, approx_tokens = 0, lines = n_lines)
            else
                name = get(fm, "name", "")
                desc = get(fm, "description", "")
                l1_chars = length(name) + length(desc)
                l1_per_skill[entry] = (
                    chars = l1_chars,
                    approx_tokens = cld(l1_chars, 4),
                    lines = n_lines,
                )
                if name != entry
                    push!(
                        errors,
                        "Frontmatter name '$name' does not match directory '$entry'",
                    )
                end
                if length(name) > 64 || !occursin(r"^[a-z0-9-]+$", name)
                    push!(errors, "Invalid skill name '$name' in skills/$entry/SKILL.md")
                end
                if isempty(desc)
                    push!(
                        errors,
                        "Empty description in skills/$entry/SKILL.md",
                    )
                elseif l1_chars > _MAX_L1_CHARS
                    push!(
                        errors,
                        "Level 1 frontmatter (name + description) exceeds $(_MAX_L1_CHARS) chars ($l1_chars) in skills/$entry/SKILL.md",
                    )
                end
                for key in sort!(collect(keys(fm)))
                    if !(key in _PORTABLE_FRONTMATTER_KEYS) || key in _FORBIDDEN_FRONTMATTER_KEYS
                        push!(
                            errors,
                            "Non-portable frontmatter key '$key' in skills/$entry/SKILL.md",
                        )
                    end
                end
            end
            _check_skill_reference_links(sdir, entry, text, errors)

            for path in _walk_files(sdir)
                rel = relpath(path, sdir)
                if basename(path) == "SKILL.md" && rel != "SKILL.md"
                    push!(errors, "Nested SKILL.md forbidden: skills/$entry/$rel")
                end
                if endswith(path, ".md")
                    _check_markdown_links(path, errors; skill_root = sdir)
                    _check_prose(path, errors)
                    if startswith(rel, "references")
                        ref_fm = _parse_frontmatter(read(path, String))
                        if ref_fm !== nothing
                            for k in ("name", "description")
                                if haskey(ref_fm, k)
                                    push!(
                                        errors,
                                        "Reference file must not carry '$k:' frontmatter: skills/$entry/$rel",
                                    )
                                end
                            end
                        end
                    end
                elseif endswith(path, ".json")
                    parsed = try
                        JSON.parse(read(path, String))
                    catch err
                        push!(errors, "Invalid JSON in skills/$entry/$rel: $err")
                        nothing
                    end
                    rel_posix = replace(rel, '\\' => '/')
                    if parsed !== nothing && _is_fixture_schema_json(rel_posix)
                        ver = parsed isa AbstractDict ?
                            get(parsed, "fixture_schema_version", nothing) : nothing
                        if !(ver isa AbstractString) ||
                                !(String(ver) in _SUPPORTED_FIXTURE_SCHEMA_VERSIONS)
                            push!(
                                errors,
                                "Invalid or missing fixture_schema_version (expected $(FIXTURE_SCHEMA_VERSION)) in skills/$entry/$rel_posix",
                            )
                        end
                    end
                    if parsed !== nothing && occursin("/data/", "/" * rel_posix)
                        for leaked in _contains_forbidden_keys(parsed, _FORBIDDEN_DATA_KEYS)
                            push!(
                                errors,
                                "Ground-truth key '$leaked' leaked into data JSON: skills/$entry/$rel_posix",
                            )
                        end
                    end
                elseif basename(path) == "SHA256SUMS"
                    append!(errors, verify_sha256sums(path))
                end
            end
        end
    end

    # 5. Verify per-skill pick-and-choose marketplace entries match `skills/`.
    mp_key = joinpath(".claude-plugin", "marketplace.json")
    if haskey(parsed_manifests, mp_key) && !isempty(checked_skills)
        mp = parsed_manifests[mp_key]
        plugins = mp isa AbstractDict ? get(mp, "plugins", Any[]) : Any[]
        by_name = Dict{String, Any}()
        if plugins isa AbstractVector
            for p in plugins
                if p isa AbstractDict && haskey(p, "name")
                    by_name[string(p["name"])] = p
                end
            end
        end
        for skill_name in checked_skills
            expected_path = "./skills/$skill_name"
            if !haskey(by_name, skill_name)
                push!(
                    errors,
                    "Missing per-skill plugin '$skill_name' in .claude-plugin/marketplace.json",
                )
            else
                entry = by_name[skill_name]
                skills_val = get(entry, "skills", Any[])
                if !(skills_val isa AbstractVector) || collect(string.(skills_val)) != [expected_path]
                    push!(
                        errors,
                        "Per-skill plugin '$skill_name' must declare skills = [\"$expected_path\"]",
                    )
                end
                if get(entry, "strict", true) !== false
                    push!(
                        errors,
                        "Per-skill plugin '$skill_name' must set strict = false",
                    )
                end
            end
        end
        if haskey(by_name, "epiaware-skills")
            bundle_skills = get(by_name["epiaware-skills"], "skills", Any[])
            bundle_set = bundle_skills isa AbstractVector ? Set(string.(bundle_skills)) : Set{String}()
            for skill_name in checked_skills
                expected_path = "./skills/$skill_name"
                if !(expected_path in bundle_set)
                    push!(
                        errors,
                        "Bundle plugin 'epiaware-skills' missing '$expected_path' in .claude-plugin/marketplace.json",
                    )
                end
            end
        end
    end
    _check_marketplace_sync(root, parsed_manifests, checked_skills, errors)

    total_l1_chars = sum((v.chars for v in values(l1_per_skill)); init = 0)
    return (
        ok = isempty(errors),
        errors = errors,
        checked_skills = checked_skills,
        l1_footprint = (
            per_skill = l1_per_skill,
            total_chars = total_l1_chars,
            total_approx_tokens = cld(total_l1_chars, 4),
        ),
    )
end

include("scaffold.jl")
include("fixtures/linelist_data_audit.jl")
include("fixtures/growth_rate_estimation.jl")
include("fixtures/delay_distribution.jl")
include("fixtures/rt_estimation.jl")
include("fixtures/nowcasting.jl")
include("fixtures/forecast_evaluation.jl")
include("fixtures/epidemic_forecasting.jl")
include("fixtures/transmission_pairs.jl")
include("fixtures/severity_estimation.jl")

end
