@testitem "DRY probabilistic presentation and diagnostic visualisation guidelines" tags = [:skills] begin
    using EpiAwarePackageTools: EpiAwarePackageTools
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skills_dir = joinpath(root, "skills")

    rt_s5_path = joinpath(skills_dir, "rt-estimation", "references", "05-report-and-handoff.md")
    ef_s5_path = joinpath(
        skills_dir, "epidemic-forecasting", "references", "05-report-and-handoff.md"
    )
    mw_s3_path = joinpath(
        skills_dir, "modelling-workflow", "references", "03-specification-and-validation.md"
    )
    mw_s4_path = joinpath(
        skills_dir, "modelling-workflow", "references", "04-integration-and-iteration.md"
    )
    gr_s5_path = joinpath(
        skills_dir, "growth-rate-estimation", "references", "05-report-and-handoff.md"
    )

    @testset "rt-estimation canonical presentation standards" begin
        rt_s5 = read(rt_s5_path, String)
        @test length(readlines(rt_s5_path)) <= 80
        @test occursin("30%", rt_s5)
        @test occursin("60%", rt_s5)
        @test occursin("90%", rt_s5)
        @test occursin(r"no median"i, rt_s5)
        @test occursin(r"50.+100"i, rt_s5)
        @test occursin(r"trajectory draws"i, rt_s5)
        @test occursin(r"y-axis"i, rt_s5)
        @test occursin("pseudolog10", rt_s5)
        @test occursin(r"quadrant|phase"i, rt_s5)
        @test occursin(r"1-week forecast"i, rt_s5)
        @test occursin(r"per-stream"i, rt_s5)
        @test occursin(r"joint"i, rt_s5)
    end

    @testset "epidemic-forecasting DRY signpost without duplication" begin
        ef_s5 = read(ef_s5_path, String)
        @test length(readlines(ef_s5_path)) <= 80
        @test occursin("rt-estimation", ef_s5)
        @test occursin(r"ribbon|quadrant"i, ef_s5)
        # DRY guard: do not duplicate canonical rt-estimation specs.
        @test !occursin("pseudolog10", ef_s5)
        @test !occursin("30%", ef_s5)
    end

    @testset "modelling-workflow diagnostic and multi-stream visualisations" begin
        mw_s3 = read(mw_s3_path, String)
        mw_s4 = read(mw_s4_path, String)
        @test length(readlines(mw_s3_path)) <= 80
        @test length(readlines(mw_s4_path)) <= 80
        @test occursin(r"prior IQR"i, mw_s3)
        @test occursin(r"divergen"i, mw_s3)
        @test occursin(r"parameter space"i, mw_s3)
        @test occursin(r"data-cutoff"i, mw_s4)
        @test occursin(r"vertical"i, mw_s4)
        @test occursin(r"un-anchored"i, mw_s4)
    end

    @testset "growth-rate-estimation doubling-time quantile mapping" begin
        gr_s5 = read(gr_s5_path, String)
        @test length(readlines(gr_s5_path)) <= 80
        @test occursin(r"quantile"i, gr_s5)
        @test occursin("ln(2) / r(t)", gr_s5)
        @test occursin(r"raw.*doubling"i, gr_s5)
        # DRY guard: do not duplicate canonical rt-estimation specs.
        @test !occursin("pseudolog10", gr_s5)
        @test !occursin("30%", gr_s5)
    end

    @testset "Prose hygiene and zero bare DIC across touched references" begin
        for p in (rt_s5_path, ef_s5_path, mw_s3_path, mw_s4_path, gr_s5_path)
            txt = read(p, String)
            @test !occursin(r"\bDIC\b", txt)
            body = startswith(txt, "---\n") ?
                replace(txt, r"^---\n.*?\n---\n"s => "") : txt
            mktemp() do tp, io
                write(io, body)
                close(io)
                EpiAwarePackageTools.test_readme_prose(tp)
            end
        end
    end
end
