@testitem "Optional Tier 1 off-truth grad_loglik vectors across core modelling skills" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    const JSON = EpiAwareSkills.JSON
    root = pkgdir(EpiAwareSkills)

    @testset "ForwardDiff declared in root Project.toml" begin
        proj = read(joinpath(root, "Project.toml"), String)
        @test occursin("ForwardDiff = \"f6369f11-7733-5829-9624-2563aa707210\"", proj)
        @test occursin(r"^ForwardDiff\s*=\s*\"1\""m, proj)
    end

    @testset "delay-distribution Tier 1 grad_loglik vectors" begin
        t1_dir = joinpath(
            root, "skills", "delay-distribution", "assets", "fixtures", "reference", "tier1"
        )
        expected_names = Dict(
            "LogNormal" => ["meanlog", "sdlog"],
            "Gamma" => ["shape", "scale"],
            "Weibull" => ["shape", "scale"],
            "Normal" => ["mean", "sd"],
        )
        for id in EpiAwareSkills.DelayDistributionFixtures.FIXTURE_IDS
            t1 = JSON.parse(read(joinpath(t1_dir, "$id.json"), String))
            @test t1["contains_truth"] === false
            for pt_key in ("theta_a", "theta_b", "theta_c")
                pt = t1["eval_points"][pt_key]
                fam = String(pt["family"])
                @test haskey(pt, "grad_param_names")
                @test haskey(pt, "grad_loglik")
                names = String.(pt["grad_param_names"])
                grad = Float64.(pt["grad_loglik"])
                @test names == expected_names[fam]
                @test length(grad) == length(names)
                @test all(isfinite, grad)
                @test any(!iszero, grad)
            end
        end
    end

    @testset "rt-estimation Tier 1 grad_loglik vectors" begin
        t1_dir = joinpath(
            root, "skills", "rt-estimation", "assets", "fixtures", "reference", "tier1"
        )
        for id in (
                "R1_step_change_delayed",
                "R2_realtime_truncated",
                "R3_overdispersed_wave",
                "R4_dayofweek_reporting",
            )
            t1 = JSON.parse(read(joinpath(t1_dir, "$id.json"), String))
            @test get(t1["tolerances"], "grad_loglik_rtol", nothing) == 1.0e-4
            for traj_key in ("a", "b", "c")
                tr = t1["trajectories"][traj_key]
                T = length(tr["R"])
                @test haskey(tr, "grad_param_names")
                @test haskey(tr, "grad_loglik")
                names = String.(tr["grad_param_names"])
                grad = Float64.(tr["grad_loglik"])
                @test names == vcat(["R[$t]" for t in 1:T], ["phi"])
                @test length(grad) == T + 1
                @test all(isfinite, grad)
                @test any(!iszero, grad)
            end
        end
    end

    @testset "nowcasting Tier 1b grad_loglik vectors" begin
        t1_path = joinpath(
            root,
            "skills",
            "nowcasting",
            "assets",
            "fixtures",
            "reference",
            "tier1",
            "tier1_checks.json",
        )
        t1b = JSON.parse(read(t1_path, String))["tier1b_observed_triangle_likelihood"]
        @test get(t1b, "grad_rtol", nothing) == 1.0e-4
        for pt in t1b["points"]
            @test haskey(pt, "grad_param_names")
            @test haskey(pt, "grad_loglik")
            @test haskey(pt, "poisson_grad_param_names")
            @test haskey(pt, "poisson_grad_loglik")
            @test String.(pt["grad_param_names"]) ==
                ["lambda_const", "shape", "scale", "phi_cell"]
            @test String.(pt["poisson_grad_param_names"]) ==
                ["lambda_const", "shape", "scale"]
            g_nb = Float64.(pt["grad_loglik"])
            g_p = Float64.(pt["poisson_grad_loglik"])
            @test length(g_nb) == 4 && all(isfinite, g_nb) && any(!iszero, g_nb)
            @test length(g_p) == 3 && all(isfinite, g_p) && any(!iszero, g_p)
        end
    end

    @testset "growth-rate-estimation Tier 1 renewal grad_loglik vector" begin
        t1_path = joinpath(
            root,
            "skills",
            "growth-rate-estimation",
            "assets",
            "fixtures",
            "reference",
            "tier1",
            "tier1_checks.json",
        )
        toy = JSON.parse(read(t1_path, String))["renewal_growth_operator_toy"]
        @test haskey(toy, "toy_y")
        @test haskey(toy, "toy_phi")
        @test haskey(toy, "toy_loglik")
        @test get(toy, "grad_rtol", nothing) == 1.0e-4
        @test haskey(toy, "grad_param_names")
        @test haskey(toy, "grad_loglik")
        T = length(toy["R_t"])
        @test String.(toy["grad_param_names"]) == vcat(["R_t[$t]" for t in 1:T], ["I0", "phi"])
        grad = Float64.(toy["grad_loglik"])
        @test length(grad) == T + 2
        @test all(isfinite, grad)
        @test any(!iszero, grad)
    end

    @testset "Stage 03 optional gradient notes and prose quality" begin
        for skill in (
                "delay-distribution",
                "rt-estimation",
                "nowcasting",
                "growth-rate-estimation",
            )
            p = joinpath(root, "skills", skill, "references", "03-verify-canonical.md")
            text = read(p, String)
            @test length(readlines(p)) <= 80
            @test occursin("grad_loglik", text)
            @test occursin("grad_param_names", text)
            @test occursin(r"optional"i, text)
            @test !occursin(r"\bDIC\b", text)
        end
    end
end
