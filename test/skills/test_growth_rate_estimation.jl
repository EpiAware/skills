@testitem "growth-rate-estimation skill structure and progressive disclosure" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "growth-rate-estimation")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    fm = EpiAwareSkills._parse_frontmatter(read(skill_md, String))
    @test fm !== nothing
    @test occursin(r"Do not use"i, get(fm, "description", ""))

    expected_stages = (
        "references/01-scope-and-audit.md",
        "references/02-specification-and-scaling.md",
        "references/03-verify-canonical.md",
        "references/04-fit-and-diagnose.md",
        "references/05-report-and-handoff.md",
    )
    expected_refs = Set(
        [
            expected_stages...,
            "references/growth-rate-pitfalls.md",
            "references/growth-rate-checklist.md",
            "references/handoff-contracts.md",
        ],
    )

    actual_refs = Set(
        "references/$f" for f in readdir(refs_dir) if endswith(f, ".md")
    )
    @test actual_refs == expected_refs

    for rel in expected_stages
        @test length(readlines(joinpath(skill_dir, rel))) <= 80
    end

    # Opt-in epiaware-packages signpost in Stage 2.
    @test occursin(
        "epiaware-packages",
        read(joinpath(refs_dir, "02-specification-and-scaling.md"), String),
    )
end

@testitem "growth-rate-estimation fixtures, checksums, parity, and invariants" tags = [:fixtures] setup = [SkillTestHelpers] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "growth-rate-estimation")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    @test isfile(joinpath(fixtures_dir, "README.md"))

    skill_text = read(joinpath(skill_dir, "SKILL.md"), String)
    @test occursin("shasum -a 256 -c SHA256SUMS", skill_text)

    manifest = EpiAwareSkills.JSON.parse(
        read(joinpath(fixtures_dir, "data", "manifest.json"), String),
    )
    t1 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(fixtures_dir, "reference", "tier1", "tier1_checks.json"),
            String
        ),
    )
    t2_g1 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(
                fixtures_dir,
                "reference",
                "tier2",
                "G1_overdispersed_changing_growth.json"
            ),
            String
        ),
    )
    t2_g2 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(
                fixtures_dir,
                "reference",
                "tier2",
                "G2_realtime_truncated_growth.json"
            ),
            String
        ),
    )
    t2_g3 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(
                fixtures_dir,
                "reference",
                "tier2",
                "G3_wallinga_lipsitch_conversion.json"
            ),
            String
        ),
    )

    @testset "Observable manifest PMFs and transpose completeness" begin
        fx_by_id = Dict(f["id"] => f for f in manifest["fixtures"])
        for id in (
                "G1_overdispersed_changing_growth",
                "G2_realtime_truncated_growth",
            )
            fx = fx_by_id[id]
            @test haskey(fx, "gi_pmf_lag1")
            @test haskey(fx, "obs_delay_pmf_lag0")
            @test isapprox(sum(Float64.(fx["gi_pmf_lag1"])), 1.0; atol = 1.0e-5)
            @test isapprox(
                sum(Float64.(fx["obs_delay_pmf_lag0"])),
                1.0;
                atol = 1.0e-5
            )
        end
        g2_fx = fx_by_id["G2_realtime_truncated_growth"]
        @test haskey(g2_fx, "reporting_delay_pmf_lag0")
        w_rep = Float64.(g2_fx["reporting_delay_pmf_lag0"])
        @test isapprox(sum(w_rep), 1.0; atol = 1.0e-5)
        g2_lines = readlines(
            joinpath(fixtures_dir, "data", "G2_realtime_truncated_growth.csv")
        )[2:end]
        F_csv = Float64[
            parse(Float64, split(line, ',')[4]) for line in g2_lines
        ]
        F_op = Float64.(
            EpiAwareSkills.GrowthRateEstimationFixtures.Convolution(w_rep)'(
                ones(length(F_csv))
            )
        )
        @test maximum(abs.(F_csv .- F_op)) < 1.0e-5
    end

    @testset "Tier 1 off-truth MGF, renewal growth, and NB2 checks" begin
        mgf_zero = t1["discrete_wallinga_lipsitch_toy"]["R_at_r_zero"]
        @test isapprox(Float64(mgf_zero), 1.0; atol = 1.0e-12)
        @test Float64(
            t1["discrete_wallinga_lipsitch_toy"]["R_at_r_pos_010"]
        ) > 1.2
        @test Float64(
            t1["discrete_wallinga_lipsitch_toy"]["R_at_r_neg_005"]
        ) < 0.9
        @test isapprox(
            Float64(t1["doubling_time_toy"]["doubling_days_at_r_010"]),
            log(2) / 0.1;
            rtol = 1.0e-6,
        )
        @test haskey(t1, "renewal_growth_operator_toy")
        rt_toy = t1["renewal_growth_operator_toy"]
        I_toy = Float64.(rt_toy["latent_I_t"])
        r_toy = Float64.(rt_toy["exact_r_t"])
        @test length(r_toy) == length(I_toy) - 1
        @test maximum(
            abs.(
                r_toy .- Float64[
                    log(I_toy[t] / I_toy[t - 1]) for t in 2:length(I_toy)
                ]
            )
        ) < 1.0e-5
    end

    @testset "Tier 2 quantitative invariants and negative controls" begin
        # G1: Both NB2 smoother and renewal-derived NB2 recover r_t = log(I_t /
        # I_{t-1}).
        @test haskey(t2_g1["truth"], "R_true")
        @test haskey(t2_g1["truth"], "I_true")
        I1_true = Float64.(t2_g1["truth"]["I_true"])
        r1_true = Float64.(t2_g1["truth"]["r_true"])
        @test maximum(
            abs.(
                r1_true .- Float64[
                    log(I1_true[t] / I1_true[t - 1])
                        for t in 2:length(I1_true)
                ]
            )
        ) < 1.0e-3
        @test haskey(t2_g1, "reference_estimators")
        g1_refs = t2_g1["reference_estimators"]
        for key in ("nb2_rw2_laplace_smoother", "renewal_derived_nb2")
            @test haskey(g1_refs, key)
            @test Float64(g1_refs[key]["r_rmse"]) < 0.03
            @test Float64(g1_refs[key]["r_coverage_95"]) >= 0.85
        end
        @test t2_g1["negative_controls"]["raw_log_ratio"]["r_rmse"] > 0.25
        g1_negs = t2_g1["negative_controls"]
        @test g1_negs["poisson_smoother"]["r_coverage_95"] < 0.65

        # G2: Both completeness-adjusted NB2 smoother and renewal-derived NB2
        # recover growth.
        @test haskey(t2_g2["truth"], "R_true")
        @test haskey(t2_g2, "reference_estimators")
        g2_refs = t2_g2["reference_estimators"]
        for key in (
                "completeness_adjusted_nb2_rw2_smoother",
                "completeness_adjusted_renewal_nb2",
            )
            @test haskey(g2_refs, key)
            @test Float64(g2_refs[key]["recent_10d_mean_r"]) > 0.04
            @test abs(
                Float64(g2_refs[key]["recent_10d_mean_r"]) -
                    Float64(t2_g2["truth"]["recent_10d_mean_r"]),
            ) < 0.03
        end
        g2_negs = t2_g2["negative_controls"]
        @test g2_negs["naive_log_linear_14d"]["slope_r"] < -0.02
        @test g2_negs["unadjusted_nb_smoother"]["recent_10d_mean_r"] < -0.02

        # G3: Exact discrete Wallinga-Lipsitch vs continuous, SI-substitution,
        # and lag-0 controls.
        high_r = last(t2_g3["conversions"])
        @test high_r["r_est"] > 0.15
        @test high_r["R_discrete_gi"] > high_r["R_si_substitution"] + 0.25
        @test abs(high_r["R_discrete_gi"] - high_r["R_continuous_gamma"]) > 0.03
        @test high_r["R_discrete_gi"] > high_r["R_lag0_shifted"] + 0.3
    end

    @testset "Deterministic regeneration parity (downgrade-compat safe)" begin
        SkillTestHelpers.assert_fixture_parity(
            EpiAwareSkills.GrowthRateEstimationFixtures, fixtures_dir
        )
    end

    @testset "Zero ground-truth metric leaks outside tier2" begin
        g1_refs = t2_g1["reference_estimators"]
        g2_negs = t2_g2["negative_controls"]
        leak_probes = String[
            string(
                round(
                    g1_refs["nb2_rw2_laplace_smoother"]["r_rmse"];
                    digits = 4
                )
            ),
            string(
                round(g1_refs["renewal_derived_nb2"]["r_rmse"]; digits = 4)
            ),
            string(
                round(g2_negs["naive_log_linear_14d"]["slope_r"]; digits = 4)
            ),
        ]
        SkillTestHelpers.assert_no_truth_leaks(
            skill_dir, leak_probes; include_tier1 = true
        )
    end
end
