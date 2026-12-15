@testitem "nowcasting reproducible calibration script, project, and citations" tags = [:fixtures] begin
    using EpiAwareSkills: EpiAwareSkills
    using Pkg: Pkg
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    cal_dir = joinpath(root, "dev", "calibration")
    script_path = joinpath(cal_dir, "nowcasting.jl")
    proj_path = joinpath(cal_dir, "Project.toml")

    @testset "Calibration environment and script hygiene" begin
        @test isdir(cal_dir)
        @test isfile(proj_path)
        @test isfile(script_path)
        @test !any(f -> endswith(f, ".py"), readdir(cal_dir))

        proj = Pkg.TOML.parsefile(proj_path)
        @test haskey(proj, "deps")
        @test haskey(proj["deps"], "Wren")
        @test haskey(proj["deps"], "ADTypes")
        @test haskey(proj["deps"], "ForwardDiff")
        @test haskey(proj["deps"], "FlexiChains")
        @test haskey(proj, "compat")
        @test haskey(proj["compat"], "Wren")

        src = read(script_path, String)
        parsed = Meta.parseall(src)
        @test parsed isa Expr
        @test parsed.head === :toplevel
        @test !occursin("Expr(:incomplete", string(parsed))

        # Covers all three scenarios, multi-paradigm benchmarks, negative
        # controls, committed-seed verification, and Wren Bayesian fitting.
        for token in (
                "NowcastingFixtures",
                "N1_stationary_overdispersed",
                "N2_report_day_of_week",
                "N3_time_varying_delay",
                "Wren",
                "@wren",
                "nuts",
                "verify_committed_seeds",
                "run_calibration",
            )
            @test occursin(token, src)
        end
    end

    @testset "Documentation citations" begin
        readme_path = joinpath(
            root, "skills", "nowcasting", "assets", "fixtures", "README.md"
        )
        dev_overview_path = joinpath(
            root,
            "docs",
            "src",
            "developer",
            "index.md"
        )
        @test occursin(
            "dev/calibration/nowcasting.jl",
            read(readme_path, String)
        )
        @test occursin(
            "dev/calibration/nowcasting.jl",
            read(dev_overview_path, String)
        )
    end
end
