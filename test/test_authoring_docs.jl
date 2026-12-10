@testitem "community authoring rubric, walkthroughs, and v1.0 governance docs" tags = [:skills] begin
    using EpiAwarePackageTools: EpiAwarePackageTools
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)

    authoring_doc = joinpath(root, "docs", "src", "developer", "authoring-skills.md")
    wt_delay_rt = joinpath(root, "docs", "src", "tutorials", "walkthroughs", "delay-to-rt.md")
    wt_nowcast_eval = joinpath(
        root,
        "docs",
        "src",
        "tutorials",
        "walkthroughs",
        "nowcast-to-evaluation.md",
    )

    @testset "all authoring and walkthrough docs exist and pass prose checks" begin
        for path in (authoring_doc, wt_delay_rt, wt_nowcast_eval)
            @test isfile(path)
            EpiAwarePackageTools.test_readme_prose(path)
        end
    end

    @testset "authoring rubric and v1.0 governance coverage" begin
        txt = read(authoring_doc, String)
        for token in (
                "50-seed",
                "95%",
                "SHA256SUMS",
                "test_readme_prose",
                "lint_skills_repo",
                "agentskills.io",
                "v1.0.0",
                "Major",
                "Minor",
                "Patch",
                "deprecat",
            )
            @test occursin(token, txt)
        end
    end

    @testset "worked walkthroughs cover commit-before-reveal, PPCs, checklists, and handoffs" begin
        d_txt = read(wt_delay_rt, String)
        @test occursin("delay-analysis-log.md", d_txt)
        @test occursin("rt-analysis-log.md", d_txt)
        @test occursin("reference/tier2/", d_txt)
        @test occursin("🟢", d_txt)
        @test occursin("🟡", d_txt)

        n_txt = read(wt_nowcast_eval, String)
        @test occursin("nowcast-analysis-log.md", n_txt)
        @test occursin("evaluation-analysis-log.md", n_txt)
        @test occursin("reference/tier2/", n_txt)
        @test occursin("log1p", n_txt)
        @test occursin("Pohle", n_txt)
    end

    @testset "docs navigation config registers new pages" begin
        cfg = read(joinpath(root, "docs", "docs_config.jl"), String)
        pages = read(joinpath(root, "docs", "pages.jl"), String)
        for rel in (
                "developer/authoring-skills.md",
                "walkthroughs/delay-to-rt.md",
                "walkthroughs/nowcast-to-evaluation.md",
            )
            @test occursin(rel, cfg)
            @test occursin(rel, pages)
        end
    end
end
