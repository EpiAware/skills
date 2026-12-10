@testitem "Cross-language (R, Stan, Julia) fixture verification suite" tags = [:cross_language] begin
    using EpiAwarePackageTools: EpiAwarePackageTools
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    xl_dir = joinpath(root, "dev", "cross_language")
    readme_path = joinpath(xl_dir, "README.md")
    workflow_path = joinpath(root, ".github", "workflows", "cross-language-fixtures.yml")

    required_files = [
        "README.md",
        "run_matrix.jl",
        "julia/verify_julia_fixtures.jl",
        "r/verify_delay_distribution.R",
        "r/verify_rt_estimation.R",
        "r/verify_nowcasting.R",
        "r/verify_forecast_evaluation.R",
        "stan/delay_latent.stan",
        "stan/rt_renewal.stan",
        "stan/verify_stan_fixtures.R",
    ]

    @testset "Directory layout, zero Python files, and Windows-safe paths" begin
        @test isdir(xl_dir)
        for rel in required_files
            @test isfile(joinpath(xl_dir, split(rel, '/')...))
        end
        @test isfile(workflow_path)

        for (dir, dirs, files) in walkdir(xl_dir)
            sort!(dirs)
            for f in sort(files)
                @test !endswith(lowercase(f), ".py")
                @test f != "mcp_config.json"
                @test f != ".mcp.json"
                rel = replace(relpath(joinpath(dir, f), xl_dir), '\\' => '/')
                @test !occursin('\\', rel)
            end
        end
    end

    @testset "Stan model contracts and workflow triggers" begin
        delay_stan = read(joinpath(xl_dir, "stan", "delay_latent.stan"), String)
        @test occursin("data {", delay_stan)
        @test occursin("parameters {", delay_stan)
        @test occursin("model {", delay_stan)
        @test occursin("_lpdf", delay_stan) || occursin("_lupdf", delay_stan)
        @test occursin("target +=", delay_stan)

        rt_stan = read(joinpath(xl_dir, "stan", "rt_renewal.stan"), String)
        @test occursin("data {", rt_stan)
        @test occursin("parameters {", rt_stan)
        @test occursin("model {", rt_stan)
        @test occursin("neg_binomial_2_lupmf", rt_stan)
        @test occursin("target +=", rt_stan)

        wf = read(workflow_path, String)
        @test occursin("schedule:", wf)
        @test occursin("workflow_dispatch:", wf)
        @test !occursin(r"^\s*pull_request:"m, wf)
        @test occursin("contents: read", wf)
        @test occursin("run_matrix.jl", wf)
    end

    @testset "dev/cross_language/README.md prose and links" begin
        prose_errors = String[]
        EpiAwareSkills._check_prose(readme_path, prose_errors)
        @test isempty(prose_errors)

        link_errors = String[]
        EpiAwareSkills._check_markdown_links(readme_path, link_errors)
        @test isempty(link_errors)

        EpiAwarePackageTools.test_readme_prose(readme_path)

        txt = read(readme_path, String)
        @test occursin("run_matrix.jl", txt)
        @test occursin("Stan", txt)
        @test occursin("Julia", txt)
        @test occursin("Rscript", txt)
    end

    @testset "Standalone Julia user verification suite (all 17 fixtures + negative controls)" begin
        mod = Module(:CrossLanguageJuliaSandbox)
        Base.include(mod, joinpath(xl_dir, "julia", "verify_julia_fixtures.jl"))

        # Verify standalone script never imports internal EpiAwareSkills fixture generators.
        src_txt = read(joinpath(xl_dir, "julia", "verify_julia_fixtures.jl"), String)
        @test !occursin("EpiAwareSkills", src_txt)
        @test !occursin("DelayDistributionFixtures", src_txt)
        @test !occursin("RtEstimationFixtures", src_txt)
        @test !occursin("NowcastingFixtures", src_txt)
        @test !occursin("ForecastEvaluationFixtures", src_txt)

        results = Base.invokelatest(mod.run_julia_suite, root)
        @test results isa AbstractVector
        @test length(results) >= 17

        expected_fixtures = Set(
            [
                "C1_dic_daily_short",
                "C2_dic_mixed_windows",
                "C3_rcens_dic",
                "C4_outbreak_trunc_partial",
                "F1e_dic_tilted_primary",
                "F5_serial_interval_signed",
                "R1_step_change_delayed",
                "R2_realtime_truncated",
                "R3_overdispersed_wave",
                "R4_dayofweek_reporting",
                "N1_stationary_overdispersed",
                "N2_report_day_of_week",
                "N3_time_varying_delay",
                "E0_unit_kernel",
                "E1_correlated_trajectories_and_scale",
                "E2_relative_scores_and_missingness",
                "E3_calibration_and_vintage_discipline",
            ]
        )
        covered = Set(string(r["fixture"]) for r in results if r["kind"] == "positive")
        @test expected_fixtures ⊆ covered

        neg_results = [r for r in results if r["kind"] == "negative_control"]
        @test length(neg_results) >= 4

        for r in results
            @test r["passed"] === true
        end
    end

    @testset "Runner markdown matrix formatter" begin
        rmod = Module(:CrossLanguageRunnerSandbox)
        Base.include(rmod, joinpath(xl_dir, "run_matrix.jl"))
        sample = [
            Dict(
                "language" => "julia",
                "domain" => "delay-distribution",
                "fixture" => "C1_dic_daily_short",
                "kind" => "positive",
                "passed" => true,
                "detail" => "ok",
            ),
            Dict(
                "language" => "r",
                "domain" => "delay-distribution",
                "fixture" => "C1_dic_daily_short",
                "kind" => "negative_control",
                "passed" => true,
                "detail" => "midpoint rejected",
            ),
        ]
        md = Base.invokelatest(rmod.format_matrix_markdown, sample)
        @test occursin("| Language | Domain | Fixture | Kind | Status | Detail |", md)
        @test occursin("C1_dic_daily_short", md)
        @test occursin("PASS", md)
    end
end
