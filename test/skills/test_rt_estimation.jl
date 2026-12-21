@testitem "rt-estimation skill, fixtures, Tier 1 invariants, and parity" tags = [:fixtures] setup = [SkillTestHelpers] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    const JSON = EpiAwareSkills.JSON
    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "rt-estimation")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")

    @testset "Stage line budgets" begin
        for stage_file in (
                "01-scope-and-audit.md",
                "02-specification.md",
                "03-verify-canonical.md",
                "04-fit-and-diagnose.md",
                "05-report-and-handoff.md",
            )
            stage_path = joinpath(skill_dir, "references", stage_file)
            @test isfile(stage_path)
            @test length(readlines(stage_path)) <= 80
        end
    end

    @testset "Deterministic regeneration parity and SHA256SUMS" begin
        SkillTestHelpers.assert_fixture_parity(
            EpiAwareSkills.RtEstimationFixtures, fixtures_dir
        )
    end

    @testset "No Tier 2 truth values leak outside reference/tier2" begin
        mod = EpiAwareSkills.RtEstimationFixtures
        truth_tokens = String[
            "1.55",
            "0.72",
            "1.25",
            "phi = 5",
            "phi=5",
            "1.45",
            "0.45",
            "1.35",
            "0.85",
            "0.95",
        ]
        # Verify scenario truth values are covered by the leak detector
        scenarios = mod._build_scenarios()
        @test first(scenarios[1].R_true) == 1.55
        @test last(scenarios[1].R_true) == 0.72
        @test scenarios[3].phi_true == 5.0

        SkillTestHelpers.assert_no_truth_leaks(
            skill_dir, truth_tokens; word_boundary = true
        )
    end

    @testset "Manifest conventions, CSV schema, and Tier 1 invariants" begin
        manifest = JSON.parse(
            read(joinpath(fixtures_dir, "data", "manifest.json"), String)
        )
        @test manifest["conventions"]["rt_index"] == "infection_day"
        @test length(manifest["fixtures"]) == 4

        ids = String[f["id"] for f in manifest["fixtures"]]
        @test ids == [
            "R1_step_change_delayed",
            "R2_realtime_truncated",
            "R3_overdispersed_wave",
            "R4_dayofweek_reporting",
        ]

        for entry in manifest["fixtures"]
            id = entry["id"]
            csv_path = joinpath(fixtures_dir, entry["csv"])
            csv_lines = readlines(csv_path)
            # Observable CSVs have 3 columns only (no precomputed completeness
            # column)
            @test first(csv_lines) == "day,dow,observed_cases"
            @test length(csv_lines) == entry["T"] + 1

            gi = Float64.(entry["gi_pmf_lag1"])
            w = Float64.(entry["obs_delay_pmf_lag0"])
            @test isapprox(sum(gi), 1.0; atol = 1.0e-6)
            @test isapprox(sum(w), 1.0; atol = 1.0e-6)
            @test all(gi .>= 0.0)
            @test all(w .>= 0.0)

            if entry["right_truncated"]
                cdf_rep = Float64.(entry["truncation_cdf_lag0"])
                @test isapprox(last(cdf_rep), 1.0; atol = 1.0e-8)
                @test first(cdf_rep) < 0.2
            end

            t1 = JSON.parse(
                read(
                    joinpath(fixtures_dir, "reference", "tier1", "$id.json"),
                    String
                )
            )
            @test t1["deterministic_mean_recursion"] === true
            @test t1["binding_check"] == "delta_loglik"
            @test length(t1["seed_history_oldest_first"]) ==
                entry["required_pre_day1_history_length"]

            ll_a = Float64(t1["trajectories"]["a"]["loglik"])
            ll_b = Float64(t1["trajectories"]["b"]["loglik"])
            ll_c = Float64(t1["trajectories"]["c"]["loglik"])
            @test isapprox(
                t1["delta_loglik"]["a_minus_b"],
                ll_a - ll_b;
                atol = 1.0e-4
            )
            @test isapprox(
                t1["delta_loglik"]["a_minus_c"],
                ll_a - ll_c;
                atol = 1.0e-4
            )

            t2 = JSON.parse(
                read(
                    joinpath(fixtures_dir, "reference", "tier2", "$id.json"),
                    String
                )
            )
            @test length(t2["truth"]["R_true"]) == entry["T"]
            @test haskey(t2["calibration"], "negative_controls")

            cb = t2["calibration"]["conjugate_baselines"]
            @test haskey(cb, "conjugate_gamma_poisson")
            @test haskey(cb, "overdispersed_betaprime")
            @test haskey(cb, "quasi_poisson")
            @test haskey(cb, "collective_relative_score_gate")
            for key in (
                    "conjugate_gamma_poisson",
                    "overdispersed_betaprime",
                    "quasi_poisson",
                )
                base_entry = cb[key]
                for metric in (
                        "nat_crps",
                        "log1p_crps",
                        "nat_wis",
                        "log1p_wis",
                        "nat_es",
                        "log1p_es",
                        "nat_vs",
                        "log1p_vs",
                    )
                    @test haskey(base_entry, metric)
                    @test Float64(base_entry[metric]) >= 0.0
                end
            end
            gate = cb["collective_relative_score_gate"]
            @test occursin("2612.07524", String(gate["rule"]))
            if id in (
                    "R1_step_change_delayed",
                    "R2_realtime_truncated",
                    "R3_overdispersed_wave",
                )
                @test Float64(gate["reference_rel_log1p_crps"]) < 1.0
                @test Float64(gate["reference_rel_log1p_wis"]) < 1.0
            end
        end
    end

    @testset "Tier 1 off-truth perturbations fail decisively" begin
        mod = EpiAwareSkills.RtEstimationFixtures
        scenarios = mod._build_scenarios()
        for idx in (1, 2)
            s = scenarios[idx]
            sim = mod._simulate_scenario(s, mod._COMMITTED_SEED)
            t1 = JSON.parse(
                read(
                    joinpath(
                        fixtures_dir,
                        "reference",
                        "tier1",
                        "$(s.id).json"
                    ),
                    String
                )
            )
            seed_hist = Float64.(t1["seed_history_oldest_first"])
            ra = Float64.(t1["trajectories"]["a"]["R"])
            rb = Float64.(t1["trajectories"]["b"]["R"])
            phi_a = Float64(t1["trajectories"]["a"]["phi"])
            dll_ref = Float64(t1["delta_loglik"]["a_minus_b"])

            eval_dll = (gi_k, w_k, comp_k; inv_nb = false) -> begin
                FU = EpiAwareSkills.FixtureUtils
                fa = FU.renewal_forward(
                    ra,
                    seed_hist,
                    gi_k,
                    w_k;
                    completeness = comp_k
                )
                fb = FU.renewal_forward(
                    rb,
                    seed_hist,
                    gi_k,
                    w_k;
                    completeness = comp_k
                )
                phi_use = inv_nb ? (1.0 / phi_a) : phi_a
                la = sum(
                    mod.logpdf(FU.nb2(fa.mu_t[t], phi_use), sim.y[t])
                        for t in 1:s.T
                )
                lb = sum(
                    mod.logpdf(FU.nb2(fb.mu_t[t], phi_use), sim.y[t])
                        for t in 1:s.T
                )
                return la - lb
            end

            # Exact implementation matches to < 1e-6
            @test isapprox(
                eval_dll(sim.gi, sim.w, sim.comp),
                dll_ref;
                rtol = 1.0e-5
            )

            # Lag-0 GI mass, lag-1 obs delay, reversed GI, inverted NB all fail
            # >> 1e-4
            gi_lag0 = vcat(0.05, 0.95 .* sim.gi[1:(end - 1)])
            w_lag1 = vcat(0.0, sim.w[1:(end - 1)]) ./ sum(sim.w[1:(end - 1)])
            @test abs(
                eval_dll(gi_lag0, sim.w, sim.comp) - dll_ref
            ) / abs(dll_ref) > 0.05
            @test abs(
                eval_dll(sim.gi, w_lag1, sim.comp) - dll_ref
            ) / abs(dll_ref) > 0.05
            @test abs(
                eval_dll(reverse(sim.gi), sim.w, sim.comp) - dll_ref
            ) / abs(dll_ref) > 0.2
            @test abs(
                eval_dll(sim.gi, sim.w, sim.comp; inv_nb = true) - dll_ref
            ) / abs(dll_ref) > 0.5
            if sim.comp !== nothing
                @test abs(
                    eval_dll(sim.gi, sim.w, nothing) - dll_ref
                ) / abs(dll_ref) > 0.5
            end
        end
    end
end
