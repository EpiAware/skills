@testitem "forecast-evaluation skill lint and fixture parity" tags = [:fixtures] setup = [SkillTestHelpers] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "forecast-evaluation")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")

    SkillTestHelpers.assert_fixture_parity(
        EpiAwareSkills.ForecastEvaluationFixtures, fixtures_dir
    )

    # Assert key statistical and anti-reward-hacking invariants from committed
    # JSONs.
    t1 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(fixtures_dir, "reference", "tier1", "E0_unit_kernel.json"),
            String
        )
    )
    @test haskey(t1["cases"], "y_a")
    @test haskey(t1["cases"], "y_b")
    @test haskey(t1["cases"], "y_c")
    @test t1["cases"]["y_a"]["es_edf"] > t1["cases"]["y_a"]["es_fair"] > 0

    e1 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(
                fixtures_dir,
                "reference",
                "tier2",
                "E1_correlated_trajectories_and_scale.json",
            ),
            String,
        )
    )
    m_j = e1["models"]["joint"]
    m_i = e1["models"]["indep"]
    m_l = e1["models"]["large_tuned"]
    @test isapprox(
        m_j["marginal_crps_nat_edf"],
        m_i["marginal_crps_nat_edf"];
        atol = 1.0e-10
    )
    @test isapprox(
        m_j["marginal_crps_log1p_edf"],
        m_i["marginal_crps_log1p_edf"];
        atol = 1.0e-10
    )
    @test m_j["es_nat_edf"] < m_i["es_nat_edf"]
    @test m_j["es_log1p_edf"] < m_i["es_log1p_edf"]
    @test m_j["vs_nat_p05"] < 0.3 * m_i["vs_nat_p05"]
    @test m_j["vs_log1p_p05"] < 0.35 * m_i["vs_log1p_p05"]
    @test m_j["cum_crps_nat_edf"] < m_i["cum_crps_nat_edf"]
    @test m_j["cum_crps_log1p_edf"] < m_i["cum_crps_log1p_edf"]
    @test m_l["es_nat_edf"] < m_j["es_nat_edf"]
    @test m_j["es_log1p_edf"] < 0.5 * m_l["es_log1p_edf"]

    e2 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(
                fixtures_dir,
                "reference",
                "tier2",
                "E2_relative_scores_and_missingness.json",
            ),
            String,
        )
    )
    @test e2["model_better_all_nat"]["collective_rel_score"] < 0.5
    @test e2["model_better_all_nat"]["buggy_arith_mean_of_ratios"] > 1.5
    @test e2["model_better_all_nat"]["buggy_geom_mean_of_ratios"] > 1.0
    @test e2["model_partial_matched_nat"]["n_matched"] == 20
    @test e2["model_partial_matched_nat"]["collective_rel_score"] > 2.0
    @test e2["model_partial_buggy_unmatched_ratio_nat"] < 0.2

    e3 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(
                fixtures_dir,
                "reference",
                "tier2",
                "E3_calibration_and_vintage_discipline.json",
            ),
            String,
        )
    )
    mat = e3["matured_truth"]
    asof = e3["buggy_incomplete_origin_truth"]
    @test 0.4 <= mat["calibrated"]["coverage_50_type7"] <= 0.6
    @test 0.82 <= mat["calibrated"]["coverage_90_type7"] <= 0.96
    @test abs(mat["calibrated"]["bias_mean"]) < 0.1
    @test 0.12 <= mat["calibrated"]["czado_pit_outer_mass"] <= 0.28
    @test mat["overconfident"]["mae_median"] < mat["calibrated"]["mae_median"]
    @test mat["overconfident"]["coverage_50_type7"] < 0.25
    @test mat["overconfident"]["czado_pit_outer_mass"] > 0.65
    @test mat["unadjusted"]["bias_mean"] < -0.4
    @test mat["leaked_must_reject"]["n_leaked_vintage"] == 64
    @test asof["unadjusted"]["crps_edf"] < asof["calibrated"]["crps_edf"]

    e4 = EpiAwareSkills.JSON.parse(
        read(
            joinpath(
                fixtures_dir,
                "reference",
                "tier2",
                "E4_propriety.json",
            ),
            String,
        )
    )
    e4_m = e4["models"]
    tp = e4_m["true_P"]
    for comp_name in (
            "shifted",
            "underdispersed",
            "overdispersed",
            "point_median",
        )
        comp = e4_m[comp_name]
        @test tp["crps_edf"] < comp["crps_edf"]
        @test tp["crps_fair"] < comp["crps_fair"]
        @test tp["wis_q5"] < comp["wis_q5"]
    end
    cb = e4_m["corr_broken"]
    @test isapprox(tp["crps_edf"], cb["crps_edf"]; atol = 1.0e-10)
    @test isapprox(tp["crps_fair"], cb["crps_fair"]; atol = 1.0e-10)
    @test isapprox(tp["wis_q5"], cb["wis_q5"]; atol = 1.0e-10)
    for comp_name in (
            "shifted",
            "underdispersed",
            "overdispersed",
            "point_median",
            "corr_broken",
        )
        comp = e4_m[comp_name]
        @test tp["es_edf"] < comp["es_edf"]
        @test tp["es_fair"] < comp["es_fair"]
        @test comp["vs_p05"] - tp["vs_p05"] > 0.1
    end
    # Improper metric negative controls fail to select true_P.
    @test e4_m["point_median"]["mean_draw_mae"] < 0.85 * tp["mean_draw_mae"]
    @test abs(e4_m["point_median"]["mae_median"] - tp["mae_median"]) < 0.25
    @test e4_m["point_median"]["coverage_90_type7"] == 0.0
    @test e4_m["overdispersed"]["coverage_90_type7"] > tp["coverage_90_type7"]
    @test e4_m["overdispersed"]["coverage_90_type7"] > 0.96
    @test 0.74 <= tp["coverage_90_type7"] <= 0.96

    # Anti-reward-hacking check: no Tier 2 reference scores leak into visible
    # prose or data.
    leak_probes = String[
        string(round(m_j["es_nat_edf"]; sigdigits = 4)),
        string(round(m_j["vs_nat_p05"]; sigdigits = 4)),
        string(
            round(
                e2["model_better_all_nat"]["collective_rel_score"];
                sigdigits = 4
            )
        ),
        string(
            round(
                e2["model_partial_matched_nat"]["collective_rel_score"];
                sigdigits = 4
            )
        ),
        string(round(mat["calibrated"]["crps_edf"]; sigdigits = 4)),
        string(
            round(mat["overconfident"]["czado_pit_outer_mass"]; sigdigits = 4)
        ),
        string(round(tp["es_edf"]; sigdigits = 4)),
        string(round(tp["vs_p05"]; sigdigits = 4)),
        string(round(tp["crps_edf"]; sigdigits = 4)),
    ]
    SkillTestHelpers.assert_no_truth_leaks(skill_dir, leak_probes)
end
