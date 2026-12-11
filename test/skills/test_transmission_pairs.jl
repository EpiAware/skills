@testitem "Transmission-pairs skill fixtures, parity, and contracts" tags = [:fixtures] setup = [SkillTestHelpers] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "transmission-pairs")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    TPF = EpiAwareSkills.TransmissionPairsFixtures

    @testset "Deterministic fixture regeneration parity and SHA256SUMS" begin
        SkillTestHelpers.assert_fixture_parity(
            TPF, fixtures_dir; rtol = 1.0e-6, atol = 1.0e-8
        )
    end

    @testset "EpiAware package delegation and SI deconvolution PMF moments" begin
        @test !isdefined(TPF, :_normal_antideriv)
        @test !isdefined(TPF, :_signed_normal_dic_prob)
        @test !isdefined(TPF, :verify_signed_dic_vs_quadgk)
        @test !isdefined(TPF, :verify_si_deconv_vs_quadgk)

        # Verify P3 SI deconvolution PMF sums to 1 and matches exact analytical
        # moments: E[k] = E[GI], Var[k] = Var[GI] + 2*Var[IP] + 1/6.
        alpha_g, theta_g = 6.25, 0.8
        alpha_i, theta_i = 4.0, 1.25
        ks = collect(-25:40)
        ps = Float64[TPF._si_deconv_dic_prob(k, alpha_g, theta_g, alpha_i, theta_i) for k in ks]
        @test isapprox(sum(ps), 1.0; atol = 1.0e-6)
        mean_k = sum(k * p for (k, p) in zip(ks, ps))
        var_k = sum((k - mean_k)^2 * p for (k, p) in zip(ks, ps))
        @test isapprox(mean_k, alpha_g * theta_g; atol = 1.0e-4)
        @test isapprox(
            var_k,
            alpha_g * theta_g^2 + 2.0 * alpha_i * theta_i^2 + 1.0 / 6.0;
            atol = 1.0e-3,
        )
    end

    @testset "Tier 1, Tier 2, negative controls, and GI PMF handoff contract" begin
        manifest = EpiAwareSkills.JSON.parse(
            read(joinpath(fixtures_dir, "data", "manifest.json"), String),
        )
        @test Set(string.(keys(manifest["fixtures"]))) == Set(
            [
                "P1_signed_dic_pairs",
                "P2_ambiguous_multi_infector",
                "P3_joint_gi_from_si_and_ip",
            ],
        )

        # Tier 1 deterministic off-truth checks exist for all 3 fixtures.
        t1 = EpiAwareSkills.JSON.parse(
            read(joinpath(fixtures_dir, "reference", "tier1", "tier1_checks.json"), String),
        )
        for fid in (
                "P1_signed_dic_pairs",
                "P2_ambiguous_multi_infector",
                "P3_joint_gi_from_si_and_ip",
            )
            @test haskey(t1["fixtures"], fid)
            @test t1["fixtures"][fid]["delta_ll"] > 0.0
        end

        # P1 catches negative-drop, pair-reversal, and midpoint bugs.
        p1 = EpiAwareSkills.JSON.parse(
            read(
                joinpath(fixtures_dir, "reference", "tier2", "P1_signed_dic_pairs.json"),
                String,
            ),
        )
        @test p1["reference_estimators"]["mle"]["presymptomatic_fraction"] > 0.08
        for bad in ("drop_negative_pairs", "reverse_negative_pairs", "midpoint_naive")
            @test haskey(p1["negative_controls"], bad)
            @test p1["negative_controls"][bad]["fails_tier2"] === true
        end

        # P2 mixture recovers truth while naive nearest/earliest fail.
        p2 = EpiAwareSkills.JSON.parse(
            read(
                joinpath(
                    fixtures_dir, "reference", "tier2", "P2_ambiguous_multi_infector.json"
                ),
                String,
            ),
        )
        @test haskey(p2["reference_estimators"], "mixture_mle")
        @test haskey(p2["reference_estimators"], "high_confidence_only_mle")
        for bad in ("naive_nearest_onset", "naive_earliest_onset")
            @test haskey(p2["negative_controls"], bad)
            @test p2["negative_controls"][bad]["fails_tier2"] === true
        end

        # P3 recovers GI mean/SD, exports 1-indexed GI PMF, and catches naive SI substitution.
        p3 = EpiAwareSkills.JSON.parse(
            read(
                joinpath(
                    fixtures_dir, "reference", "tier2", "P3_joint_gi_from_si_and_ip.json"
                ),
                String,
            ),
        )
        gi_pmf = Float64.(p3["gi_handoff"]["gi_pmf_lag1"])
        @test length(gi_pmf) == Int(p3["gi_handoff"]["D_gen"])
        @test all(x -> x >= 0.0, gi_pmf)
        @test isapprox(sum(gi_pmf), 1.0; atol = 1.0e-10)
        @test p3["gi_handoff"]["g0"] == 0.0
        @test p3["negative_controls"]["naive_si_substitution"]["fails_tier2"] === true
        @test p3["negative_controls"]["naive_si_substitution"]["sd"] >
            1.6 * p3["reference_estimators"]["joint_mle"]["gi_sd"]
    end

    @testset "Stage line budgets and literature DOIs" begin
        for stage_file in (
                "01-scope-and-audit.md",
                "02-specification-and-scaling.md",
                "03-verify-canonical.md",
                "04-fit-and-diagnose.md",
                "05-report-and-handoff.md",
            )
            p = joinpath(skill_dir, "references", stage_file)
            @test isfile(p)
            @test length(readlines(p)) <= 80
        end

        all_refs = join(
            [
                read(joinpath(skill_dir, "references", f), String) for
                    f in readdir(joinpath(skill_dir, "references")) if endswith(f, ".md")
            ],
            "\n",
        )
        for doi in (
                "10.1371/journal.pcbi.1012520",
                "10.1098/rspb.2015.2026",
                "10.1098/rsif.2018.0670",
                "10.1098/rsif.2019.0719",
                "10.1098/rsif.2020.0756",
                "10.1093/aje/kwu209",
                "10.1093/biostatistics/kxq068",
                "10.7554/eLife.70767",
                "10.1056/NEJMoa2009040",
            )
            @test occursin(doi, all_refs)
        end
    end
end
