const _DEFAULT_SKILLS_REPO_URL = "https://github.com/EpiAware/skills"

function _strip_frontmatter(text::AbstractString)::String
    norm = replace(text, "\r\n" => "\n")
    lines = split(norm, '\n')
    isempty(lines) && return String(norm)
    strip(lines[1]) == "---" || return String(norm)
    closing_idx = findnext(l -> strip(l) == "---", lines, 2)
    closing_idx === nothing && return String(norm)
    body_start = closing_idx + 1
    while body_start <= length(lines) && isempty(strip(lines[body_start]))
        body_start += 1
    end
    body_start > length(lines) && return ""
    return join(lines[body_start:end], '\n')
end

function _rewrite_links_in_segment(
        segment::AbstractString,
        rewriter,
    )::String
    return replace(
        segment,
        r"(\[[^\]]+\]\()([^)]+)(\))" => function (full)
            m = match(r"^(\[[^\]]+\]\()([^)]+)(\))$", full)
            m === nothing && return full
            prefix = _capture_string(m, 1)
            raw_target = _capture_string(m, 2)
            suffix = _capture_string(m, 3)
            return string(prefix, rewriter(strip(raw_target)), suffix)
        end,
    )
end

function _rewrite_inline_markdown_links(
        line::AbstractString,
        rewriter,
    )::String
    occursin('`', line) || return _rewrite_links_in_segment(line, rewriter)
    io = IOBuffer()
    i = firstindex(line)
    last_idx = lastindex(line)
    seg_start = i
    while i <= last_idx
        if line[i] == '`'
            if seg_start < i
                write(
                    io,
                    _rewrite_links_in_segment(
                        line[seg_start:prevind(line, i)],
                        rewriter,
                    ),
                )
            end
            tick_start = i
            tick_len = 0
            while i <= last_idx && line[i] == '`'
                tick_len += 1
                i = nextind(line, i)
            end
            delim = repeat('`', tick_len)
            close_pos = i <= last_idx ? findnext(delim, line, i) : nothing
            if close_pos === nothing
                write(io, line[tick_start:last_idx])
                return String(take!(io))
            end
            # Ensure closing delimiter is an exact run of `tick_len` backticks.
            while close_pos !== nothing
                after = nextind(line, last(close_pos))
                if after <= last_idx && line[after] == '`'
                    skip = after
                    while skip <= last_idx && line[skip] == '`'
                        skip = nextind(line, skip)
                    end
                    close_pos = skip <= last_idx ?
                        findnext(delim, line, skip) : nothing
                else
                    break
                end
            end
            if close_pos === nothing
                write(io, line[tick_start:last_idx])
                return String(take!(io))
            end
            write(io, line[tick_start:last(close_pos)])
            i = nextind(line, last(close_pos))
            seg_start = i
        else
            i = nextind(line, i)
        end
    end
    if seg_start <= last_idx
        write(io, _rewrite_links_in_segment(line[seg_start:last_idx], rewriter))
    end
    return String(take!(io))
end

function _rewrite_skill_markdown(
        text::AbstractString,
        rewriter,
    )::String
    lines = split(replace(text, "\r\n" => "\n"), '\n')
    out = Vector{String}(undef, length(lines))
    in_fence = false
    for (idx, raw) in enumerate(lines)
        line = String(raw)
        if startswith(lstrip(line), "```")
            in_fence = !in_fence
            out[idx] = line
        elseif in_fence
            out[idx] = line
        else
            out[idx] = _rewrite_inline_markdown_links(line, rewriter)
        end
    end
    return join(out, '\n')
end

function _split_target_anchor(raw::AbstractString)::Tuple{String, String}
    hash_idx = findfirst('#', raw)
    hash_idx === nothing && return (String(raw), "")
    return (
        String(raw[firstindex(raw):prevind(raw, hash_idx)]),
        String(raw[hash_idx:end]),
    )
end

function _is_external_or_anchor(raw::AbstractString)::Bool
    return isempty(raw) ||
        startswith(raw, "http://") ||
        startswith(raw, "https://") ||
        startswith(raw, "mailto:") ||
        startswith(raw, "#") ||
        startswith(raw, "file://") ||
        startswith(raw, "@")
end

function _github_asset_url(
        skill_dir::AbstractString,
        skill_name::AbstractString,
        asset_rel::AbstractString,
        anchor::AbstractString,
        repo_url::AbstractString,
    )::String
    clean_rel = rstrip(asset_rel, '/')
    disk_path = isempty(clean_rel) ? joinpath(skill_dir, "assets") :
        joinpath(skill_dir, "assets", split(clean_rel, '/')...)
    kind = isdir(disk_path) ? "tree" : "blob"
    base = rstrip(repo_url, '/')
    suffix = isempty(asset_rel) ? "assets" : "assets/$asset_rel"
    return "$base/$kind/main/skills/$skill_name/$suffix$anchor"
end

function _rewrite_link_target(
        raw::AbstractString,
        skill_dir::AbstractString,
        skill_name::AbstractString,
        is_router::Bool,
        repo_url::AbstractString,
    )::String
    _is_external_or_anchor(raw) && return String(raw)
    path_part, anchor = _split_target_anchor(raw)
    if is_router
        if startswith(path_part, "references/")
            return string(path_part[(length("references/") + 1):end], anchor)
        elseif startswith(path_part, "assets/")
            asset_rel = path_part[(length("assets/") + 1):end]
            return _github_asset_url(
                skill_dir,
                skill_name,
                asset_rel,
                anchor,
                repo_url,
            )
        end
    else
        if path_part == "../SKILL.md"
            return string("index.md", anchor)
        elseif startswith(path_part, "../assets/")
            asset_rel = path_part[(length("../assets/") + 1):end]
            return _github_asset_url(
                skill_dir,
                skill_name,
                asset_rel,
                anchor,
                repo_url,
            )
        end
    end
    return String(raw)
end

function _make_link_rewriter(
        skill_dir::AbstractString,
        skill_name::AbstractString,
        is_router::Bool,
        repo_url::AbstractString,
    )
    return raw -> _rewrite_link_target(
        raw,
        skill_dir,
        skill_name,
        is_router,
        repo_url,
    )
end

function _meta_block(
        skill_name::AbstractString,
        src_rel::AbstractString,
        repo_url::AbstractString,
    )::String
    base = rstrip(repo_url, '/')
    return "```@meta\nEditURL = " *
        "\"$base/blob/main/skills/$skill_name/$src_rel\"\n```\n"
end

function _metadata_callout(
        skill_name::AbstractString,
        fm::Union{Nothing, Dict{String, String}},
        skill_dir::AbstractString,
        repo_url::AbstractString,
    )::String
    base = rstrip(repo_url, '/')
    lines = String["!!! note \"Skill metadata\""]
    push!(lines, "    - **Skill**: `$skill_name`")
    if fm !== nothing
        desc = strip(get(fm, "description", ""))
        isempty(desc) || push!(lines, "    - **Description**: $desc")
        lic = strip(get(fm, "license", ""))
        isempty(lic) || push!(lines, "    - **Licence**: $lic")
    end
    push!(
        lines,
        "    - **Source**: [`skills/$skill_name/SKILL.md`]" *
            "($base/blob/main/skills/$skill_name/SKILL.md)",
    )
    if isdir(joinpath(skill_dir, "assets", "fixtures"))
        push!(
            lines,
            "    - **Fixtures**: [Fixture catalogue]" *
                "(../../reference/fixture-catalogue.md) and " *
                "[`skills/$skill_name/assets/fixtures/`]" *
                "($base/tree/main/skills/$skill_name/assets/fixtures)",
        )
    end
    return join(lines, '\n')
end

function _insert_after_h1(body::AbstractString, block::AbstractString)::String
    lines = split(body, '\n')
    h1_idx = findfirst(l -> startswith(strip(l), "# "), lines)
    if h1_idx === nothing
        return string(block, "\n\n", body)
    end
    head = join(lines[1:h1_idx], '\n')
    tail_idx = h1_idx + 1
    while tail_idx <= length(lines) && isempty(strip(lines[tail_idx]))
        tail_idx += 1
    end
    if tail_idx > length(lines)
        return string(head, "\n\n", block, "\n")
    end
    tail = join(lines[tail_idx:end], '\n')
    return string(head, "\n\n", block, "\n\n", tail)
end

@doc """
    render_skill_docs(root::AbstractString = pkgdir(EpiAwareSkills); out_dir, repo_url) -> Vector{String}

Render every shipped skill under `skills/<name>/` into Documenter-ready Markdown
sub-pages under `out_dir` (`docs/src/skills/<name>/index.md` for `SKILL.md` and
`docs/src/skills/<name>/<ref>.md` for each `references/<ref>.md`).

YAML frontmatter in `SKILL.md` is converted into a metadata admonition directly
under the page's top-level heading, each page receives an `EditURL` `@meta`
block pointing to its source file, and relative links to `references/`,
`../SKILL.md`, and `assets/` are rewritten outside fenced code blocks and inline
backtick spans. Stale generated subdirectories under `out_dir` are removed while
preserving `out_dir/index.md`.

# Arguments
- `root::AbstractString`: Repository root containing `skills/`. Defaults to `pkgdir(EpiAwareSkills)`.

# Keyword Arguments
- `out_dir::AbstractString`: Destination directory for rendered skill folders. Defaults to `joinpath(root, "docs", "src", "skills")`.
- `repo_url::AbstractString`: GitHub repository URL used for `EditURL` and `assets/` links. Defaults to `"https://github.com/EpiAware/skills"`.

# Returns
- `Vector{String}`: Sorted paths of all rendered Markdown files.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           mkpath(joinpath(dir, "skills", "demo", "references"))
           write(
               joinpath(dir, "skills", "demo", "SKILL.md"),
               "---\\nname: demo\\ndescription: Demo skill.\\nlicense: MIT\\n---\\n\\n# Demo\\n\\nSee [guide](references/guide.md).\\n",
           )
           write(joinpath(dir, "skills", "demo", "references", "guide.md"), "# Guide\\n\\nBack to [router](../SKILL.md).\\n")
           files = render_skill_docs(dir)
           length(files) == 2 && isfile(joinpath(dir, "docs", "src", "skills", "demo", "index.md"))
       end
true
```
"""
function render_skill_docs(
        root::AbstractString = something(pkgdir(EpiAwareSkills), pwd());
        out_dir::AbstractString = joinpath(root, "docs", "src", "skills"),
        repo_url::AbstractString = _DEFAULT_SKILLS_REPO_URL,
    )::Vector{String}
    skills_dir = joinpath(root, "skills")
    isdir(skills_dir) || return String[]

    mkpath(out_dir)
    for entry in readdir(out_dir)
        entry_path = joinpath(out_dir, entry)
        isdir(entry_path) && rm(entry_path; recursive = true, force = true)
    end

    written = String[]
    skill_names = sort!(
        String[
            d for d in readdir(skills_dir) if
                !startswith(d, ".") && isdir(joinpath(skills_dir, d)) &&
                isfile(joinpath(skills_dir, d, "SKILL.md"))
        ],
    )

    for skill in skill_names
        sdir = joinpath(skills_dir, skill)
        dest_dir = joinpath(out_dir, skill)
        mkpath(dest_dir)

        skill_raw = read(joinpath(sdir, "SKILL.md"), String)
        fm = _parse_frontmatter(skill_raw)
        router_rewriter = _make_link_rewriter(sdir, skill, true, repo_url)
        body = _rewrite_skill_markdown(
            _strip_frontmatter(skill_raw),
            router_rewriter,
        )
        callout = _metadata_callout(skill, fm, sdir, repo_url)
        rendered_router = string(
            _meta_block(skill, "SKILL.md", repo_url),
            "\n",
            chomp(_insert_after_h1(body, callout)),
            "\n",
        )
        router_out = joinpath(dest_dir, "index.md")
        write(router_out, rendered_router)
        push!(written, router_out)

        refs_dir = joinpath(sdir, "references")
        if isdir(refs_dir)
            ref_rewriter = _make_link_rewriter(sdir, skill, false, repo_url)
            for ref in sort!(
                    String[f for f in readdir(refs_dir) if endswith(f, ".md")],
                )
                # DocumenterVitepress prints comments as text, so drop the ones
                # that mark the generated part of a package card.
                ref_raw = replace(
                    read(joinpath(refs_dir, ref), String),
                    r"^<!-- generated:(start|end) -->\r?\n"m => "",
                )
                ref_body = _rewrite_skill_markdown(
                    replace(ref_raw, "\r\n" => "\n"),
                    ref_rewriter,
                )
                rendered_ref = string(
                    _meta_block(skill, "references/$ref", repo_url),
                    "\n",
                    chomp(ref_body),
                    "\n",
                )
                ref_out = joinpath(dest_dir, ref)
                write(ref_out, rendered_ref)
                push!(written, ref_out)
            end
        end
    end

    sort!(written)
    return written
end
