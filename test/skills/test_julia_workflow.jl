@testitem "julia-workflow skill structure and frontmatter" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "julia-workflow")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)
    @test length(readlines(skill_md)) <= 50

    fm = EpiAwareSkills._parse_frontmatter(read(skill_md, String))
    @test fm !== nothing
    @test get(fm, "license", "") == "MIT"
    desc = get(fm, "description", "")
    @test occursin("juliaup", desc)
    @test occursin("--project=.", desc)
    @test occursin("AgentREPL.jl", desc)
    @test occursin(r"Do not use"i, desc)

    expected_refs = Set(
        [
            "references/juliaup-and-projects.md",
            "references/agent-repl-mcp.md",
        ]
    )
    actual_refs = Set(
        "references/$f" for f in readdir(refs_dir) if endswith(f, ".md")
    )
    @test actual_refs == expected_refs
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
