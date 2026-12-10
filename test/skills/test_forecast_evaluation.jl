@testitem "forecast-evaluation skill lint and fixture parity" begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    res = lint_skills_repo(root)
    @test res.ok
    @test isempty(res.errors)
    @test "forecast-evaluation" in res.checked_skills

    skill_dir = joinpath(root, "skills", "forecast-evaluation")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    @test isempty(verify_sha256sums(joinpath(fixtures_dir, "SHA256SUMS")))

    # Router line count budget (<= 50 lines) and pinned SHA256SUMS digest.
    router_text = read(joinpath(skill_dir, "SKILL.md"), String)
    router_lines = split(chomp(router_text), '\n')
    @test length(router_lines) <= 50
    sums_digest = bytes2hex(EpiAwareSkills.sha256(read(joinpath(fixtures_dir, "SHA256SUMS"))))
    @test occursin(sums_digest, router_text)

    function _json_approx_equal(a, b; rtol::Float64 = 1.0e-5, atol::Float64 = 1.0e-6)
        if a isa AbstractDict && b isa AbstractDict
            keys(a) == keys(b) || return false
            return all(k -> _json_approx_equal(a[k], b[k]; rtol = rtol, atol = atol), keys(a))
        elseif a isa AbstractVector && b isa AbstractVector
            length(a) == length(b) || return false
            return all(i -> _json_approx_equal(a[i], b[i]; rtol = rtol, atol = atol), eachindex(a))
        elseif !(a isa Bool) && !(b isa Bool) && a isa Real && b isa Real
            return isapprox(Float64(a), Float64(b); rtol = rtol, atol = atol)
        end
        return a == b
    end

    # Regenerate fixtures into a temp directory and assert parity.
    mktempdir() do tmp
        EpiAwareSkills.ForecastEvaluationFixtures.generate_forecast_evaluation_fixtures(tmp)
        for sub in ("data", joinpath("reference", "tier1"), joinpath("reference", "tier2"))
            gen_sub = joinpath(tmp, sub)
            ref_sub = joinpath(fixtures_dir, sub)
            gen_files = sort(readdir(gen_sub))
            ref_files = sort(readdir(ref_sub))
            @test gen_files == ref_files
            for fname in gen_files
                gen_path = joinpath(gen_sub, fname)
                ref_path = joinpath(ref_sub, fname)
                if endswith(fname, ".json")
                    @test _json_approx_equal(
                        EpiAwareSkills.JSON.parse(read(gen_path, String)),
                        EpiAwareSkills.JSON.parse(read(ref_path, String)),
                    )
                else
                    @test read(gen_path) == read(ref_path)
                end
            end
        end
    end

    # Assert key statistical and anti-reward-hacking invariants from committed JSONs.
    t1 = EpiAwareSkills.JSON.parse(
        read(joinpath(fixtures_dir, "reference", "tier1", "E0_unit_kernel.json"), String)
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
    @test isapprox(m_j["marginal_crps_nat_edf"], m_i["marginal_crps_nat_edf"]; atol = 1.0e-10)
    @test isapprox(
        m_j["marginal_crps_log1p_edf"], m_i["marginal_crps_log1p_edf"]; atol = 1.0e-10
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

    # Anti-reward-hacking check: no Tier 2 reference scores leak into visible prose or data.
    leak_probes = String[
        string(round(m_j["es_nat_edf"]; sigdigits = 4)),
        string(round(m_j["vs_nat_p05"]; sigdigits = 4)),
        string(round(e2["model_better_all_nat"]["collective_rel_score"]; sigdigits = 4)),
        string(round(e2["model_partial_matched_nat"]["collective_rel_score"]; sigdigits = 4)),
        string(round(mat["calibrated"]["crps_edf"]; sigdigits = 4)),
        string(round(mat["overconfident"]["czado_pit_outer_mass"]; sigdigits = 4)),
    ]
    visible_files = String[
        joinpath(skill_dir, "SKILL.md"),
        joinpath(fixtures_dir, "README.md"),
        joinpath(fixtures_dir, "data", "manifest.json"),
    ]
    refs_dir = joinpath(skill_dir, "references")
    for fname in readdir(refs_dir)
        endswith(fname, ".md") && push!(visible_files, joinpath(refs_dir, fname))
    end
    for fpath in visible_files
        txt = read(fpath, String)
        for probe in leak_probes
            @test !occursin(probe, txt)
        end
    end
end
