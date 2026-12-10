@testitem "modelling-workflow orchestrator skill structure and grounding" tags = [:skills] begin
    using EpiAwarePackageTools: EpiAwarePackageTools
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "modelling-workflow")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)
    @test length(readlines(skill_md)) <= 50

    content = read(skill_md, String)
    fm_match = match(r"\A---\n(.*?)\n---\n"s, content)
    @test fm_match !== nothing
    frontmatter = fm_match.captures[1]

    @test occursin(r"^name:\s*modelling-workflow$"m, frontmatter)
    @test occursin(r"^license:\s*MIT$"m, frontmatter)
    @test occursin(r"Do not use"i, frontmatter)
    @test !occursin(r"^disable-model-invocation:"m, frontmatter)
    @test !occursin(r"^user-invocable:"m, frontmatter)
    @test length(frontmatter) <= 750

    desc_match = match(r"^description:\s*(.*?)(?=^[a-z0-9_-]+:|\z)"ms, frontmatter)
    @test desc_match !== nothing
    desc_clean = replace(strip(String(desc_match.captures[1])), r"\s+" => " ")
    @test length(desc_clean) <= 650

    expected_stages = (
        "references/01-question-and-dags.md",
        "references/02-inference-and-implementation.md",
        "references/03-specification-and-validation.md",
        "references/04-integration-and-iteration.md",
    )
    expected_refs = Set(
        [
            expected_stages...,
            "references/skill-routing-and-handoffs.md",
        ],
    )

    linked_refs = Set{String}()
    for m in eachmatch(r"\]\((references/[^)]+)\)", content)
        rel = String(m.captures[1])
        push!(linked_refs, rel)
        @test isfile(joinpath(skill_dir, rel))
        @test count(==('/'), rel) == 1
    end
    @test linked_refs == expected_refs

    actual_refs = Set("references/$f" for f in readdir(refs_dir) if endswith(f, ".md"))
    @test actual_refs == expected_refs

    for rel in expected_refs
        @test length(readlines(joinpath(skill_dir, rel))) <= 80
    end

    @testset "literature grounding and shipped-skill routing" begin
        all_text = join(
            [
                content,
                (
                    read(joinpath(refs_dir, f), String) for
                        f in sort(readdir(refs_dir)) if endswith(f, ".md")
                )...,
            ],
            "\n",
        )
        for link in (
                "https://github.com/seabbs/a-workflow-for-infectious-disease-modelling",
                "https://arxiv.org/abs/2011.01808",
                "https://doi.org/10.1111/rssa.12378",
                "https://arxiv.org/abs/1804.06788",
                "https://doi.org/10.1371/journal.pcbi.1011575",
                "https://doi.org/10.1371/journal.pcbi.1012520",
                "https://doi.org/10.1371/journal.pcbi.1008409",
            )
            @test occursin(link, all_text)
        end

        routing_text = read(joinpath(refs_dir, "skill-routing-and-handoffs.md"), String)
        for shipped in (
                "linelist-data-audit",
                "delay-distribution",
                "transmission-pairs",
                "growth-rate-estimation",
                "nowcasting",
                "rt-estimation",
                "severity-estimation",
                "epidemic-forecasting",
                "forecast-evaluation",
                "epiaware-packages",
                "julia-workflow",
            )
            @test occursin(shipped, routing_text)
            @test occursin(
                "https://github.com/EpiAware/skills/tree/main/skills/$shipped",
                routing_text,
            )
        end

        # Opt-in EpiAware package routing in Stages 02 and 04.
        @test occursin(
            "epiaware-packages",
            read(joinpath(refs_dir, "02-inference-and-implementation.md"), String),
        )
        @test occursin(
            "epiaware-packages",
            read(joinpath(refs_dir, "04-integration-and-iteration.md"), String),
        )
    end

    @testset "docs page exists and passes prose check" begin
        doc_path = joinpath(root, "docs", "src", "skills", "modelling-workflow.md")
        @test isfile(doc_path)
        EpiAwarePackageTools.test_readme_prose(doc_path)
    end
end
