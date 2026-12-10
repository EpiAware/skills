@testitem "epiaware-contributing skill structure and frontmatter" tags = [:skills] begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    res = lint_skills_repo(root)
    @test res.ok
    @test isempty(res.errors)
    @test "epiaware-contributing" in res.checked_skills

    skill_dir = joinpath(root, "skills", "epiaware-contributing")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)

    lines = readlines(skill_md)
    @test length(lines) <= 40

    content = read(skill_md, String)
    fm_match = match(r"\A---\n(.*?)\n---\n"s, content)
    @test fm_match !== nothing
    frontmatter = fm_match.captures[1]

    @test occursin(r"^name:\s*epiaware-contributing$"m, frontmatter)
    @test occursin(r"^license:\s*MIT$"m, frontmatter)
    desc_match = match(r"^description:\s*(.+)$"m, frontmatter)
    @test desc_match !== nothing
    desc = strip(desc_match.captures[1])
    @test 1 <= length(desc) <= 1024
    @test occursin("EpiAware", desc)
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
            "references/package-tooling-and-qa.md",
            "references/ad-and-workflows.md",
        ]
    )
    @test linked_files == expected_refs

    actual_refs = Set(
        "references/$f" for f in readdir(refs_dir) if endswith(f, ".md")
    )
    @test actual_refs == expected_refs

    for (r, _, files) in walkdir(skill_dir)
        if r != skill_dir
            @test !("SKILL.md" in files)
        end
        for f in files
            endswith(f, ".md") || continue
            md_text = read(joinpath(r, f), String)
            for m in eachmatch(r"\[[^\]]+\]\(([^)]+)\)", md_text)
                raw = strip(m.captures[1])
                if !startswith(raw, "http://") &&
                        !startswith(raw, "https://") &&
                        !startswith(raw, "#")
                    resolved = normpath(joinpath(r, first(split(raw, '#'))))
                    @test startswith(resolved, normpath(skill_dir) * Base.Filesystem.path_separator)
                end
            end
        end
    end
end

@testitem "epiaware-contributing signposting contracts" tags = [:skills] begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "epiaware-contributing")
    skill_text = read(joinpath(skill_dir, "SKILL.md"), String)
    tooling_text = read(
        joinpath(skill_dir, "references", "package-tooling-and-qa.md"), String
    )
    ad_text = read(
        joinpath(skill_dir, "references", "ad-and-workflows.md"), String
    )

    # Reference files must not carry L1 skill frontmatter keys.
    for ref_text in (tooling_text, ad_text)
        @test !startswith(ref_text, "---\n")
        @test !occursin(r"^name:"m, ref_text)
        @test !occursin(r"^description:"m, ref_text)
    end

    # Router signposts epiaware-packages for the canonical modelling inventory
    # and names contributor infrastructure and key boundary packages.
    for token in (
            "`epiaware-packages`",
            "https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages",
            "CensoredDistributions.jl",
            "ModifiedDistributions.jl",
            "ComposableRecurrences.jl",
            "ComposableTuringIDModels.jl",
            "EpiAwareADTools.jl",
            "EpiAwarePackageTools.jl",
        )
        @test occursin(token, skill_text)
    end

    # Tooling reference signposts package kit, Taskfile, Runic, QA, and docs.
    for token in (
            "EpiAwarePackageTools",
            "scaffold",
            "scaffold_generate",
            "EPIAWARE_MANAGED_OVERRIDE",
            "Taskfile.yml",
            "Runic",
            "TestItemRunner",
            "ExplicitImports",
            "DocStringExtensions",
            "docs/docs_config.jl",
            "DocumenterVitepress",
        )
        @test occursin(token, tooling_text)
    end

    # AD and workflow reference signposts ADTools, ADRegistry, ColPrac, and julia-workflow.
    for token in (
            "EpiAwareADTools.jl",
            "ADRegistry",
            "ForwardDiff",
            "ReverseDiff",
            "Enzyme",
            "Mooncake",
            "ColPrac",
            "julia-workflow",
            "Pkg.test()",
        )
        @test occursin(token, ad_text)
    end
end
