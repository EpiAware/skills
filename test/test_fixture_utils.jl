@testitem "FixtureUtils shared helpers and FIXTURE_SUITES contract" tags = [:fixtures] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    const JSON = EpiAwareSkills.JSON

    @testset "FixtureUtils helpers" begin
        @test isdefined(EpiAwareSkills, :FixtureUtils)
        FU = EpiAwareSkills.FixtureUtils

        # censored_pmf (lag 0 and lag 1, normalises to 1)
        w0 = FU.censored_pmf(FU.Gamma(2.0, 2.5), 14; lag_start = 0)
        @test length(w0) == 15
        @test isapprox(sum(w0), 1.0; atol = 1.0e-12)
        @test all(>=(0.0), w0)

        w1 = FU.censored_pmf(FU.Gamma(6.25, 0.8), 15; lag_start = 1)
        @test length(w1) == 15
        @test isapprox(sum(w1), 1.0; atol = 1.0e-12)
        @test all(>=(0.0), w1)

        # nb2 mean/variance convention: Var(Y) = mu + mu^2 / phi
        d_nb = FU.nb2(20.0, 5.0)
        @test d_nb isa FU.NegativeBinomial
        @test isapprox(FU.mean(d_nb), 20.0; rtol = 1.0e-12)
        @test isapprox(FU.var(d_nb), 20.0 + 20.0^2 / 5.0; rtol = 1.0e-12)
        @test isfinite(FU.logpdf(d_nb, 18))

        # renewal_forward with completeness and day-of-week multiplier
        gi = Float64[0.2, 0.5, 0.3]
        obs = Float64[0.6, 0.4]
        hist = Float64[10.0, 11.0, 12.0]
        R = fill(1.2, 7)
        comp = Float64[1.0, 1.0, 1.0, 1.0, 0.9, 0.7, 0.5]
        dow = Float64[1.1, 1.0, 1.0, 1.0, 1.0, 0.95, 0.95]
        fwd = FU.renewal_forward(R, hist, gi, obs; completeness = comp, dow = dow)
        @test length(fwd.I_t) == 7
        @test length(fwd.mu_t) == 7
        @test all(>(0.0), fwd.I_t)
        @test all(>(0.0), fwd.mu_t)

        # mle_cov and delta_se on exact quadratic NLL
        nll(x) = 2.0 * (x[1] - 1.0)^2 + 8.0 * (x[2] - 3.0)^2
        cov_mat = FU.mle_cov(nll, [1.0, 3.0])
        @test size(cov_mat) == (2, 2)
        @test isapprox(cov_mat, [0.25 0.0; 0.0 0.0625]; atol = 1.0e-6)
        se = FU.delta_se(x -> 2.0 * x[1] + x[2], [1.0, 3.0], cov_mat)
        @test isapprox(se, sqrt(4.0 * 0.25 + 0.0625); atol = 1.0e-6)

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

        # write_csv header + rows including empty fields
        mktempdir() do dir
            csv_path = joinpath(dir, "demo.csv")
            FU.write_csv(
                csv_path,
                ["id", "val", "note"],
                [(1, 2.5, ""), (2, 3.0, "ok")],
            )
            @test read(csv_path, String) == "id,val,note\n1,2.5,\n2,3.0,ok\n"
        end
    end

    @testset "FIXTURE_SUITES registry and uniform generate contract" begin
        @test isdefined(EpiAwareSkills, :FIXTURE_SUITES)
        suites = EpiAwareSkills.FIXTURE_SUITES
        names = Set(String(first(p)) for p in suites)
        @test names == Set(
            [
                "delay-distribution",
                "epidemic-forecasting",
                "forecast-evaluation",
                "growth-rate-estimation",
                "linelist-data-audit",
                "nowcasting",
                "rt-estimation",
                "severity-estimation",
                "transmission-pairs",
            ]
        )
        for (_, mod) in suites
            @test mod isa Module
            @test isdefined(mod, :generate)
            @test mod.generate isa Function
        end

        @test !isdefined(EpiAwareSkills.DelayDistributionFixtures, :verify_delay_fixtures)
        @test !isdefined(
            EpiAwareSkills.SeverityEstimationFixtures, :verify_severity_estimation_fixtures
        )
    end
end
