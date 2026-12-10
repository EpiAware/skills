# Cross-client manifest, structure, L1 budget, and per-skill isolation validator.
# Offline checks run inside `Pkg.test()`; live CLI checks run via `--with-cli`.
#
# Usage:
#   julia --project=. dev/validate_cross_client.jl
#   julia --project=. dev/validate_cross_client.jl --with-cli

module CrossClientValidate

    using EpiAwareSkills: EpiAwareSkills

    const MAX_SKILL_NAME_CHARS = 64
    const MAX_SPEC_DESC_CHARS = 1024
    const MAX_L1_FRONTMATTER_CHARS = 650
    const MAX_ROUTER_LINES = 50

    const _SKIP_DIRS = (".git", "worktrees", "node_modules", "build")

    const CmdResult = NamedTuple{(:ok, :output), Tuple{Bool, String}}
    const SkillBudget = NamedTuple{
        (:name, :lines, :l1_chars), Tuple{String, Int, Int},
    }

    function _default_root()::String
        return dirname(@__DIR__)
    end

    function _norm_posix(path::AbstractString)::String
        return rstrip(replace(normpath(abspath(path)), '\\' => '/'), '/')
    end

    function _is_inside(path::AbstractString, root::AbstractString)::Bool
        np = _norm_posix(path)
        nr = _norm_posix(root)
        return np == nr || startswith(np, nr * "/")
    end

    function _resolve_posix_rel(root::AbstractString, rel::AbstractString)::String
        parts = split(replace(rel, '\\' => '/'), '/'; keepempty = false)
        return isempty(parts) ? String(root) : joinpath(root, parts...)
    end

    function _parse_json_file(
            root::AbstractString,
            rel_posix::AbstractString,
            errors::Vector{String},
        )
        path = _resolve_posix_rel(root, rel_posix)
        if !isfile(path)
            push!(errors, "Missing required manifest: $rel_posix")
            return nothing
        end
        return try
            EpiAwareSkills.JSON.parse(read(path, String))
        catch err
            push!(errors, "Invalid JSON in $rel_posix: $err")
            nothing
        end
    end

    function _nonempty_string(obj, key::AbstractString)::Union{Nothing, String}
        obj isa AbstractDict || return nothing
        haskey(obj, key) || return nothing
        val = obj[key]
        val isa AbstractString || return nothing
        s = strip(String(val))
        return isempty(s) ? nothing : String(s)
    end

    function _discover_skill_dirs(root::AbstractString)::Vector{String}
        skills_dir = joinpath(root, "skills")
        isdir(skills_dir) || return String[]
        found = String[]
        for entry in sort(readdir(skills_dir))
            startswith(entry, ".") && continue
            isdir(joinpath(skills_dir, entry)) && push!(found, entry)
        end
        return found
    end

    function validate_antigravity_manifests(root::AbstractString)::Vector{String}
        errors = String[]

        plugin = _parse_json_file(root, "plugin.json", errors)
        if plugin !== nothing
            if !(plugin isa AbstractDict)
                push!(errors, "plugin.json must be a JSON object")
            else
                for key in ("name", "version", "repository")
                    if _nonempty_string(plugin, key) === nothing
                        push!(errors, "plugin.json missing non-empty string '$key'")
                    end
                end
                author = get(plugin, "author", nothing)
                if !(author isa AbstractDict) || _nonempty_string(author, "name") === nothing
                    push!(errors, "plugin.json missing author.name")
                end
                logo = _nonempty_string(plugin, "logo")
                if logo === nothing
                    push!(errors, "plugin.json missing non-empty 'logo' path")
                else
                    logo_path = _resolve_posix_rel(root, logo)
                    if !_is_inside(logo_path, root) || !isfile(logo_path)
                        push!(errors, "plugin.json logo path does not exist inside repo: $logo")
                    end
                end
            end
        end

        agents_skills = _parse_json_file(root, ".agents/skills.json", errors)
        if agents_skills !== nothing
            entries = agents_skills isa AbstractDict ? get(agents_skills, "entries", nothing) : nothing
            if !(entries isa AbstractVector) || isempty(entries)
                push!(errors, ".agents/skills.json must declare a non-empty 'entries' array")
            else
                for (idx, item) in enumerate(entries)
                    rel = _nonempty_string(item, "path")
                    if rel === nothing
                        push!(errors, ".agents/skills.json entry #$idx missing non-empty 'path'")
                        continue
                    end
                    resolved = _resolve_posix_rel(root, rel)
                    if !_is_inside(resolved, root) || !isdir(resolved)
                        push!(
                            errors,
                            ".agents/skills.json path does not exist inside repo: $rel",
                        )
                    end
                end
            end
        end

        for (dir, dirs, filenames) in walkdir(root)
            filter!(d -> !(d in _SKIP_DIRS), dirs)
            for fname in filenames
                if fname == "mcp_config.json" || fname == ".mcp.json"
                    rel = replace(relpath(joinpath(dir, fname), root), '\\' => '/')
                    push!(errors, "Auto-started MCP config forbidden: $rel")
                end
            end
        end

        return errors
    end

    function validate_claude_marketplace(root::AbstractString)::Vector{String}
        errors = String[]

        if isfile(joinpath(root, ".claude-plugin", "plugin.json"))
            push!(
                errors,
                "Root .claude-plugin/plugin.json conflicts with strict: false marketplace entries",
            )
        end

        mp = _parse_json_file(root, ".claude-plugin/marketplace.json", errors)
        mp === nothing && return errors
        if !(mp isa AbstractDict)
            push!(errors, ".claude-plugin/marketplace.json must be a JSON object")
            return errors
        end

        mp_name = _nonempty_string(mp, "name")
        if mp_name === nothing || !occursin(r"^[a-z0-9-]+$", mp_name)
            push!(errors, ".claude-plugin/marketplace.json missing valid kebab-case 'name'")
        end
        owner = get(mp, "owner", nothing)
        if !(owner isa AbstractDict) || _nonempty_string(owner, "name") === nothing
            push!(errors, ".claude-plugin/marketplace.json missing owner.name")
        end

        plugins = get(mp, "plugins", nothing)
        if !(plugins isa AbstractVector) || isempty(plugins)
            push!(errors, ".claude-plugin/marketplace.json must declare a non-empty 'plugins' array")
            return errors
        end

        by_name = Dict{String, Any}()
        for (idx, entry) in enumerate(plugins)
            if !(entry isa AbstractDict)
                push!(errors, "Marketplace plugin #$idx must be a JSON object")
                continue
            end
            name = _nonempty_string(entry, "name")
            if name === nothing
                push!(errors, "Marketplace plugin #$idx missing non-empty 'name'")
                continue
            end
            if haskey(by_name, name)
                push!(errors, "Duplicate plugin '$name' in .claude-plugin/marketplace.json")
            else
                by_name[name] = entry
            end
            if _nonempty_string(entry, "description") === nothing
                push!(errors, "Marketplace plugin '$name' missing non-empty 'description'")
            end
            if _nonempty_string(entry, "source") != "./"
                push!(errors, "Marketplace plugin '$name' must set source = \"./\"")
            end
            if get(entry, "strict", true) !== false
                push!(errors, "Marketplace plugin '$name' must set strict = false")
            end
            skill_paths = get(entry, "skills", nothing)
            if !(skill_paths isa AbstractVector) || isempty(skill_paths)
                push!(errors, "Marketplace plugin '$name' must declare a non-empty 'skills' array")
            else
                for sp in skill_paths
                    s = string(sp)
                    if !startswith(s, "./skills/")
                        push!(errors, "Marketplace plugin '$name' skill path must start with './skills/': $s")
                        continue
                    end
                    resolved = _resolve_posix_rel(root, s[3:end])
                    if !_is_inside(resolved, root) || !isfile(joinpath(resolved, "SKILL.md"))
                        push!(errors, "Marketplace plugin '$name' points to missing skill: $s")
                    end
                end
            end
        end

        discovered = _discover_skill_dirs(root)
        for skill in discovered
            expected = ["./skills/$skill"]
            if !haskey(by_name, skill)
                push!(errors, "Missing per-skill plugin '$skill' in .claude-plugin/marketplace.json")
            else
                sp = get(by_name[skill], "skills", Any[])
                if !(sp isa AbstractVector) || collect(string.(sp)) != expected
                    push!(
                        errors,
                        "Per-skill plugin '$skill' must declare skills = [\"./skills/$skill\"]",
                    )
                end
            end
        end

        if !isempty(discovered)
            if !haskey(by_name, "epiaware-skills")
                push!(errors, "Missing bundle plugin 'epiaware-skills' in .claude-plugin/marketplace.json")
            else
                b_sp = get(by_name["epiaware-skills"], "skills", Any[])
                b_set = b_sp isa AbstractVector ? Set(string.(b_sp)) : Set{String}()
                for skill in discovered
                    expected_path = "./skills/$skill"
                    if !(expected_path in b_set)
                        push!(
                            errors,
                            "Bundle plugin 'epiaware-skills' missing '$expected_path'",
                        )
                    end
                end
            end
        end

        return errors
    end

    function validate_agentskills_structure(
            root::AbstractString;
            max_router_lines::Int = MAX_ROUTER_LINES,
            max_l1_chars::Int = MAX_L1_FRONTMATTER_CHARS,
        )
        errors = String[]
        skills = _discover_skill_dirs(root)
        per_skill = SkillBudget[]
        total_l1_chars = 0

        for skill in skills
            sdir = joinpath(root, "skills", skill)
            skill_md = joinpath(sdir, "SKILL.md")
            if !isfile(skill_md)
                push!(errors, "Missing SKILL.md in skills/$skill")
                continue
            end

            for (dir, dirs, filenames) in walkdir(sdir)
                filter!(d -> !(d in _SKIP_DIRS), dirs)
                for fname in filenames
                    if fname == "SKILL.md" && normpath(joinpath(dir, fname)) != normpath(skill_md)
                        rel = replace(relpath(joinpath(dir, fname), sdir), '\\' => '/')
                        push!(errors, "Nested SKILL.md forbidden: skills/$skill/$rel")
                    end
                end
            end

            text = read(skill_md, String)
            nlines = length(split(text, '\n'))
            if nlines > max_router_lines
                push!(
                    errors,
                    "Router skills/$skill/SKILL.md exceeds $max_router_lines lines ($nlines)",
                )
            end

            fm = EpiAwareSkills._parse_frontmatter(text)
            if fm === nothing
                push!(errors, "Missing YAML frontmatter in skills/$skill/SKILL.md")
                continue
            end

            name = get(fm, "name", "")
            desc = get(fm, "description", "")
            if name != skill
                push!(errors, "Frontmatter name '$name' does not match directory '$skill'")
            end
            if isempty(name) || length(name) > MAX_SKILL_NAME_CHARS || !occursin(r"^[a-z0-9-]+$", name)
                push!(errors, "Invalid skill name '$name' in skills/$skill/SKILL.md")
            end
            if isempty(desc) || length(desc) > MAX_SPEC_DESC_CHARS
                push!(
                    errors,
                    "Invalid description length ($(length(desc))) in skills/$skill/SKILL.md",
                )
            end
            l1_chars = length(name) + length(desc)
            total_l1_chars += l1_chars
            if l1_chars > max_l1_chars
                push!(
                    errors,
                    "L1 frontmatter budget exceeded in skills/$skill/SKILL.md ($l1_chars > $max_l1_chars chars)",
                )
            end
            push!(per_skill, (name = skill, lines = nlines, l1_chars = l1_chars))
        end

        return (
            ok = isempty(errors),
            errors = errors,
            skills = skills,
            total_l1_chars = total_l1_chars,
            per_skill = per_skill,
        )
    end

    function _default_cmd_runner(cmd::Cmd, cwd::AbstractString)::CmdResult
        io = IOBuffer()
        proc = run(
            pipeline(ignorestatus(Cmd(cmd; dir = cwd)); stdout = io, stderr = io),
        )
        return (ok = success(proc), output = String(take!(io)))
    end

    function _strip_ansi(text::AbstractString)::String
        return String(replace(text, r"\e\[[0-9;]*[A-Za-z]" => ""))
    end

    function _skills_cmd_prefix(skills_bin::Union{Nothing, AbstractString})::Vector{String}
        return skills_bin === nothing ? ["npx", "--yes", "skills"] : [String(skills_bin)]
    end

    function validate_cli_tools(
            root::AbstractString,
            skills::AbstractVector{<:AbstractString};
            runner = _default_cmd_runner,
            claude_bin::Union{Nothing, AbstractString} = Sys.which("claude"),
            skills_bin::Union{Nothing, AbstractString} = Sys.which("skills"),
        )::Vector{String}
        errors = String[]
        abs_root = abspath(root)
        mp_path = joinpath(abs_root, ".claude-plugin", "marketplace.json")

        claude_cmd = if claude_bin === nothing
            `npx --yes @anthropic-ai/claude-code plugin validate --strict $mp_path`
        else
            `$claude_bin plugin validate --strict $mp_path`
        end
        claude_res = runner(claude_cmd, abs_root)
        if !claude_res.ok
            push!(
                errors,
                "claude plugin validate --strict failed: $(strip(claude_res.output))",
            )
        end

        prefix = _skills_cmd_prefix(skills_bin)
        list_cmd = Cmd(vcat(prefix, ["add", abs_root, "--list"]))
        list_res = runner(list_cmd, abs_root)
        if !list_res.ok
            push!(
                errors,
                "skills add --list failed: $(strip(list_res.output))",
            )
        else
            clean_list = _strip_ansi(list_res.output)
            for skill in skills
                pat = Regex("(?<![a-z0-9-])$(skill)(?![a-z0-9-])")
                if !occursin(pat, clean_list)
                    push!(errors, "skills add --list output missing '$skill'")
                end
            end
        end

        for skill in skills
            mktempdir() do tmpdir
                iso_cmd = Cmd(
                    vcat(
                        prefix,
                        [
                            "add",
                            abs_root,
                            "--skill",
                            String(skill),
                            "--agent",
                            "claude-code",
                            "--copy",
                            "-y",
                            "--bypass-audit",
                        ],
                    ),
                )
                iso_res = runner(iso_cmd, tmpdir)
                if !iso_res.ok
                    push!(
                        errors,
                        "Per-skill isolation install failed for '$skill': $(strip(iso_res.output))",
                    )
                    return nothing
                end
                skills_out = joinpath(tmpdir, ".claude", "skills")
                if !isdir(skills_out)
                    push!(
                        errors,
                        "Per-skill isolation install for '$skill' created no .claude/skills directory",
                    )
                    return nothing
                end
                installed = sort(
                    filter(
                        d -> isdir(joinpath(skills_out, d)),
                        readdir(skills_out),
                    ),
                )
                if installed != [String(skill)]
                    push!(
                        errors,
                        "Per-skill isolation leak for '$skill': installed $(join(installed, ", "))",
                    )
                elseif !isfile(joinpath(skills_out, skill, "SKILL.md"))
                    push!(
                        errors,
                        "Per-skill isolation install for '$skill' missing SKILL.md",
                    )
                end
                return nothing
            end
        end

        return errors
    end

    function validate_cross_client(
            root::AbstractString = _default_root();
            with_cli::Bool = false,
            run_repo_lint::Bool = false,
            runner = _default_cmd_runner,
            claude_bin::Union{Nothing, AbstractString} = Sys.which("claude"),
            skills_bin::Union{Nothing, AbstractString} = Sys.which("skills"),
        )
        errors = String[]
        append!(errors, validate_antigravity_manifests(root))
        append!(errors, validate_claude_marketplace(root))
        struct_res = validate_agentskills_structure(root)
        append!(errors, struct_res.errors)

        if run_repo_lint
            lint_res = EpiAwareSkills.lint_skills_repo(root)
            append!(errors, lint_res.errors)
        end
        if with_cli
            append!(
                errors,
                validate_cli_tools(
                    root,
                    struct_res.skills;
                    runner = runner,
                    claude_bin = claude_bin,
                    skills_bin = skills_bin,
                ),
            )
        end

        return (
            ok = isempty(errors),
            errors = errors,
            skills = struct_res.skills,
            total_l1_chars = struct_res.total_l1_chars,
            per_skill = struct_res.per_skill,
        )
    end

    function parse_args(args::AbstractVector{<:AbstractString})
        root = _default_root()
        with_cli = false
        skip_repo_lint = false
        show_help = false
        i = 1
        while i <= length(args)
            arg = String(args[i])
            if arg == "--root"
                i < length(args) || error("Missing value for --root")
                i += 1
                root = String(args[i])
            elseif arg == "--with-cli"
                with_cli = true
            elseif arg == "--skip-repo-lint"
                skip_repo_lint = true
            elseif arg in ("-h", "--help")
                show_help = true
            else
                error("Unknown option: $arg")
            end
            i += 1
        end
        return (
            root = root,
            with_cli = with_cli,
            skip_repo_lint = skip_repo_lint,
            show_help = show_help,
        )
    end

    function main(args::AbstractVector{<:AbstractString} = ARGS)::Int
        opts = parse_args(args)
        if opts.show_help
            println(
                "Usage: julia --project=. dev/validate_cross_client.jl [--root DIR] [--with-cli] [--skip-repo-lint]",
            )
            return 0
        end
        res = validate_cross_client(
            opts.root;
            with_cli = opts.with_cli,
            run_repo_lint = !opts.skip_repo_lint,
        )
        println(
            "Cross-client validation checked $(length(res.skills)) skills (total L1 frontmatter: $(res.total_l1_chars) chars).",
        )
        for s in res.per_skill
            println("  - $(s.name): $(s.lines) lines, $(s.l1_chars) L1 chars")
        end
        if !res.ok
            println(stderr, "Cross-client validation failed with $(length(res.errors)) error(s):")
            for err in res.errors
                println(stderr, "  - $err")
            end
            return 1
        end
        println("Cross-client validation passed.")
        return 0
    end

end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(CrossClientValidate.main(ARGS))
end
