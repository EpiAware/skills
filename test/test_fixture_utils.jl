@testitem "FixtureUtils shared helpers and FIXTURE_SUITES contract" tags = [:fixtures] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @test_throws, @testset

    const JSON = EpiAwareSkills.JSON

    @testset "FixtureUtils helpers" begin
        @test isdefined(EpiAwareSkills, :FixtureUtils)
        FU = EpiAwareSkills.FixtureUtils

        # censored_pmf (lag 0 and lag 1, normalises to 1)
        w0 = FU.censored_pmf(FU.Uniform(0.0, 4.0), 6; lag_start = 0)
        @test length(w0) == 7
        @test isapprox(sum(w0), 1.0; atol = 1.0e-12)
        @test all(>=(0.0), w0)

        w1 = FU.censored_pmf(FU.Uniform(0.5, 4.5), 6; lag_start = 1)
        @test length(w1) == 6
        @test isapprox(sum(w1), 1.0; atol = 1.0e-12)
        @test all(>=(0.0), w1)

        # nb2 mean/variance convention: Var(Y) = mu + mu^2 / phi
        ref = FU.NegativeBinomial(5.0, 5.0 / (5.0 + 20.0))
        d_nb = FU.nb2(20.0, 5.0)
        y = 0:1000
        p = FU.pdf.(d_nb, y)
        nb_mean = sum(p .* y)
        nb_var = sum(p .* (y .- nb_mean) .^ 2)
        @test isapprox(nb_mean, 20.0; rtol = 1.0e-9)
        @test isapprox(nb_var, 20.0 + 20.0^2 / 5.0; rtol = 1.0e-9)
        @test isfinite(FU.pdf(d_nb, 18))
        @test FU.pdf.(d_nb, 0:200) ≈ FU.pdf.(ref, 0:200) rtol = 1.0e-12

        # renewal_forward with vector history and scalar I0 dispatch
        gi = Float64[0.2, 0.5, 0.3]
        obs = Float64[0.6, 0.4]
        hist = Float64[10.0, 11.0, 12.0]
        R = fill(1.2, 7)
        comp = Float64[1.0, 1.0, 1.0, 1.0, 0.9, 0.7, 0.5]
        dow = Float64[1.1, 1.0, 1.0, 1.0, 1.0, 0.95, 0.95]
        fwd = FU.renewal_forward(
            R,
            hist,
            gi,
            obs;
            completeness = comp,
            dow = dow
        )
        @test length(fwd.I_t) == 7
        @test length(fwd.mu_t) == 7
        @test all(>(0.0), fwd.I_t)
        @test all(>(0.0), fwd.mu_t)

        fwd_i0 = FU.renewal_forward(
            R,
            12.0,
            gi,
            obs;
            completeness = comp,
            dow = dow
        )
        @test length(fwd_i0.seed_history) == max(length(gi), length(obs) - 1)
        @test fwd_i0.r0 > 0.0
        fwd_ref = FU.renewal_forward(
            R, fwd_i0.seed_history, gi, obs; completeness = comp, dow = dow
        )
        @test isapprox(fwd_i0.I_t, fwd_ref.I_t; rtol = 1.0e-12)
        @test isapprox(fwd_i0.mu_t, fwd_ref.mu_t; rtol = 1.0e-12)

        # mle_cov and delta_se on exact quadratic NLL (AutoForwardDiff and
        # AutoFiniteDiff)
        nll(x) = 2.0 * (x[1] - 1.0)^2 + 8.0 * (x[2] - 3.0)^2
        cov_mat = FU.mle_cov(nll, [1.0, 3.0])
        @test size(cov_mat) == (2, 2)
        @test isapprox(cov_mat, [0.25 0.0; 0.0 0.0625]; atol = 1.0e-6)
        cov_fd = FU.mle_cov(nll, [1.0, 3.0], FU.AutoFiniteDiff())
        @test isapprox(cov_fd, cov_mat; atol = 1.0e-6)
        se = FU.delta_se(x -> 2.0 * x[1] + x[2], [1.0, 3.0], cov_mat)
        @test isapprox(se, sqrt(4.0 * 0.25 + 0.0625); atol = 1.0e-6)
        se_fd = FU.delta_se(
            x -> 2.0 * x[1] + x[2], [1.0, 3.0], cov_mat, FU.AutoFiniteDiff()
        )
        @test isapprox(se_fd, se; atol = 1.0e-6)

        # optimize_checked returns converged result and throws on
        # non-convergence
        res_ok = FU.optimize_checked(nll, [0.0, 0.0], FU.Optim.LBFGS())
        @test isapprox(FU.Optim.minimizer(res_ok), [1.0, 3.0]; atol = 1.0e-6)
        @test_throws ErrorException FU.optimize_checked(
            nll,
            [100.0, 100.0],
            FU.Optim.NelderMead(),
            FU.Optim.Options(; iterations = 1),
        )

        # save_json deterministic key sorting and NaN/Inf handling
        mktempdir() do dir
            p1 = joinpath(dir, "a.json")
            p2 = joinpath(dir, "b.json")
            d1 = Dict{String, Any}(
                "z" => 1,
                "a" => Dict("y" => NaN, "x" => Inf, "k" => 1.0 / 3.0),
                "0-19" => true,
            )
            d2 = Dict{String, Any}(
                "0-19" => true,
                "a" => Dict("k" => 1.0 / 3.0, "x" => Inf, "y" => NaN),
                "z" => 1,
            )
            FU.save_json(p1, d1)
            FU.save_json(p2, d2)
            @test read(p1, String) == read(p2, String)
            parsed = JSON.parse(read(p1, String))
            @test parsed["a"]["y"] === nothing
            @test parsed["a"]["x"] === nothing
            @test parsed["0-19"] === true
        end

        # write_csv header + rows (vector of tuples and matrix) including empty
        # fields
        mktempdir() do dir
            csv_path = joinpath(dir, "demo.csv")
            FU.write_csv(
                csv_path,
                ["id", "val", "note"],
                [(1, 2.5, ""), (2, 3.0, "ok")],
            )
            @test read(csv_path, String) == "id,val,note\n1,2.5,\n2,3.0,ok\n"

            mat_path = joinpath(dir, "mat.csv")
            FU.write_csv(mat_path, ["day", "count"], [1 10; 2 20])
            @test read(mat_path, String) == "day,count\n1,10\n2,20\n"
        end
    end

    @testset "FIXTURE_SUITES registry and uniform generate contract" begin
        suites = EpiAwareSkills.FIXTURE_SUITES
        names = Set(String(first(p)) for p in suites)
        skills_dir = joinpath(pkgdir(EpiAwareSkills), "skills")
        on_disk = Set(
            s for s in readdir(skills_dir) if
                isdir(joinpath(skills_dir, s, "assets", "fixtures"))
        )
        @test names == on_disk
        for (_, mod) in suites
            @test mod isa Module
            @test isdefined(mod, :generate)
            @test mod.generate isa Function
        end
    end
end
