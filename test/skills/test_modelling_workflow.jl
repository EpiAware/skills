@testitem "modelling-workflow orchestrator skill structure and grounding" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "modelling-workflow")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    content = read(skill_md, String)
    fm = EpiAwareSkills._parse_frontmatter(content)
    @test fm !== nothing
    @test occursin(r"Do not use"i, get(fm, "description", ""))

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
end
