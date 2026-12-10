@testitem "epiaware-contributing skill structure and frontmatter" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "epiaware-contributing")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)
    @test length(readlines(skill_md)) <= 40

    fm = EpiAwareSkills._parse_frontmatter(read(skill_md, String))
    @test fm !== nothing
    @test get(fm, "license", "") == "MIT"
    desc = get(fm, "description", "")
    @test occursin("EpiAware", desc)
    @test occursin(r"Do not use"i, desc)

    expected_refs = Set(
        [
            "references/package-tooling-and-qa.md",
            "references/ad-and-workflows.md",
        ]
    )
    actual_refs = Set(
        "references/$f" for f in readdir(refs_dir) if endswith(f, ".md")
    )
    @test actual_refs == expected_refs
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
