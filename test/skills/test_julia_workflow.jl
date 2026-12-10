@testitem "julia-workflow skill structure and frontmatter" tags = [:skills] begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    res = lint_skills_repo(root)
    @test res.ok
    @test isempty(res.errors)
    @test "julia-workflow" in res.checked_skills

    skill_dir = joinpath(root, "skills", "julia-workflow")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)

    lines = readlines(skill_md)
    @test length(lines) <= 50

    content = read(skill_md, String)
    fm_match = match(r"\A---\n(.*?)\n---\n"s, content)
    @test fm_match !== nothing
    frontmatter = fm_match.captures[1]

    @test occursin(r"^name:\s*julia-workflow$"m, frontmatter)
    @test occursin(r"^license:\s*MIT$"m, frontmatter)
    desc_match = match(r"^description:\s*(.+)$"m, frontmatter)
    @test desc_match !== nothing
    desc = strip(desc_match.captures[1])
    @test 1 <= length(desc) <= 1024
    @test occursin("juliaup", desc)
    @test occursin("--project=.", desc)
    @test occursin("AgentREPL.jl", desc)
    @test occursin(r"Do not use"i, desc)

    # Keep L1 frontmatter portable across agentskills.io, Gemini CLI, and Claude Code.
    @test !occursin(r"^disable-model-invocation:"m, frontmatter)
    @test !occursin(r"^user-invocable:"m, frontmatter)

    # Verify one-level-deep links and no nested SKILL.md files.
    linked_files = Set{String}()
    for m in eachmatch(r"\]\((references/[^)]+)\)", content)
        rel = m.captures[1]
        push!(linked_files, rel)
        @test isfile(joinpath(skill_dir, rel))
        @test count(==('/'), rel) == 1
    end

    expected_refs = Set(
        [
            "references/juliaup-and-projects.md",
            "references/agent-repl-mcp.md",
        ]
    )
    @test linked_files == expected_refs

    actual_refs = Set(
        joinpath("references", f) for f in readdir(refs_dir) if endswith(f, ".md")
    )
    @test actual_refs == expected_refs

    for (r, _, files) in walkdir(skill_dir)
        if r != skill_dir
            @test !("SKILL.md" in files)
        end
    end
end

@testitem "julia-workflow consent invariant and reference contracts" tags = [:skills] begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "julia-workflow")
    skill_text = read(joinpath(skill_dir, "SKILL.md"), String)
    juliaup_text = read(
        joinpath(skill_dir, "references", "juliaup-and-projects.md"), String
    )
    repl_text = read(
        joinpath(skill_dir, "references", "agent-repl-mcp.md"), String
    )

    # Consent invariant: never ship root or plugin MCP configs that auto-start servers.
    @test !isfile(joinpath(root, "mcp_config.json"))
    @test !isfile(joinpath(root, ".mcp.json"))
    for (dir, dirs, files) in walkdir(root)
        filter!(d -> !(d in (".git", "worktrees", "node_modules", "build")), dirs)
        @test !("mcp_config.json" in files)
        @test !(".mcp.json" in files)
    end

    # Reference files must not carry L1 skill frontmatter keys.
    for ref_text in (juliaup_text, repl_text)
        @test !startswith(ref_text, "---\n")
        @test !occursin(r"^name:"m, ref_text)
        @test !occursin(r"^description:"m, ref_text)
    end

    # Broad consent-gate presence across router and both references.
    for text in (skill_text, juliaup_text, repl_text)
        @test occursin(r"read-only"i, text)
        @test occursin(r"confirm|agreement|consent"i, text)
    end

    # Key technical identifiers stay intact across edits.
    @test occursin("juliaup", juliaup_text)
    @test occursin("--project=.", juliaup_text)
    @test occursin("Pkg.test()", juliaup_text)

    @test occursin("https://github.com/samtalki/AgentREPL.jl", repl_text)
    @test occursin("@AgentREPL", repl_text)
    @test occursin("claude mcp add", repl_text)
    @test occursin("\"julia-repl\"", repl_text)
    @test occursin("Pkg.test()", repl_text)
end
