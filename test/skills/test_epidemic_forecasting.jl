@testitem "epidemic-forecasting skill, fixtures, Tier 1 invariants, and parity" tags = [:fixtures] setup = [SkillTestHelpers] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    const JSON = EpiAwareSkills.JSON
    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "epidemic-forecasting")
    refs_dir = joinpath(skill_dir, "references")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")

    @testset "Skill structure, line budgets, and reference contracts" begin
        skill_md = joinpath(skill_dir, "SKILL.md")
        fm = EpiAwareSkills._parse_frontmatter(read(skill_md, String))
        @test fm !== nothing
        @test occursin(r"Do not use"i, get(fm, "description", ""))

        expected_refs = Set(
            [
                "references/01-scope-and-audit.md",
                "references/02-specification-and-scaling.md",
                "references/03-verify-canonical.md",
                "references/04-fit-and-diagnose.md",
                "references/05-report-and-handoff.md",
                "references/forecasting-pitfalls.md",
                "references/forecasting-checklist.md",
            ]
        )
        actual_refs = Set(
            "references/$f" for f in readdir(refs_dir) if endswith(f, ".md")
        )
        @test actual_refs == expected_refs

        for stage_file in (
                "01-scope-and-audit.md",
                "02-specification-and-scaling.md",
                "03-verify-canonical.md",
                "04-fit-and-diagnose.md",
                "05-report-and-handoff.md",
            )
            stage_path = joinpath(refs_dir, stage_file)
            @test isfile(stage_path)
            @test length(readlines(stage_path)) <= 80
        end

        # Opt-in EpiAware routing points to standalone epiaware-packages skill
        # in Stage 2.
        stage2_txt = read(
            joinpath(refs_dir, "02-specification-and-scaling.md"),
            String
        )
        @test occursin("`epiaware-packages`", stage2_txt)

        # Handoff to forecast-evaluation uses shared quantile grid and joint
        # draws.
        stage5 = read(joinpath(refs_dir, "05-report-and-handoff.md"), String)
        @test occursin(
            "0.01, 0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99",
            stage5
        )
        @test occursin(
            "origin_date,reference_date,horizon,draw_id,value",
            stage5
        )
        @test occursin("`forecast-evaluation`", stage5)
    end

    @testset "Deterministic regeneration parity and SHA256SUMS" begin
        mod = EpiAwareSkills.EpidemicForecastingFixtures
        SkillTestHelpers.assert_fixture_parity(mod, fixtures_dir)
    end

    @testset "Zero Tier 2 truth or future counts leak outside reference/tier2" begin
        mod = EpiAwareSkills.EpidemicForecastingFixtures
        scenarios = mod._build_scenarios()
        @test length(scenarios) == 3

        # Collect distinctive non-trivial truth tokens to guard against leaks.
        truth_tokens = String[
            "1.35",
            "0.85",
            "1.25",
            "1.15",
            "phi = 5",
            "phi=5",
            "phi = 25",
        ]
        SkillTestHelpers.assert_no_truth_leaks(
            skill_dir, truth_tokens; word_boundary = true
        )
    end

    @testset "Manifest conventions, CSV schema, Tier 1, and Tier 2 invariants" begin
        manifest = JSON.parse(
            read(joinpath(fixtures_dir, "data", "manifest.json"), String)
        )
        @test manifest["conventions"]["horizon_days"] == 28
        @test manifest["conventions"]["horizon_weeks"] == 4
        @test length(manifest["fixtures"]) == 3

        ids = String[f["id"] for f in manifest["fixtures"]]
        @test ids == [
            "F1_turning_point_widening",
            "F2_realtime_truncated_forecast",
            "F3_overdispersed_horizons",
        ]

        for entry in manifest["fixtures"]
            id = entry["id"]
            csv_path = joinpath(fixtures_dir, entry["csv"])
            csv_lines = readlines(csv_path)
            @test first(csv_lines) == "day,dow,observed_cases"
            # Observable CSV strictly ends at origin T_obs (zero future
            # leakage).
            @test length(csv_lines) == entry["T_obs"] + 1

            gi = Float64.(entry["gi_pmf_lag1"])
            w = Float64.(entry["obs_delay_pmf_lag0"])
            @test isapprox(sum(gi), 1.0; atol = 1.0e-5)
            @test isapprox(sum(w), 1.0; atol = 1.0e-5)
            @test first(w) > 0.0

            t1 = JSON.parse(
                read(
                    joinpath(fixtures_dir, "reference", "tier1", "$id.json"),
                    String
                )
            )
            @test t1["contains_truth"] === false
            @test t1["binding_check"] == "delta_loglik"
            @test length(t1["trajectories"]["a"]["mu_t"]) ==
                entry["T_obs"] + entry["H"]
            ll_a = Float64(t1["trajectories"]["a"]["loglik_obs"])
            ll_b = Float64(t1["trajectories"]["b"]["loglik_obs"])
            ll_c = Float64(t1["trajectories"]["c"]["loglik_obs"])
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
            @test length(t2["truth"]["y_future_daily"]) == entry["H"]
            @test length(t2["truth"]["y_future_weekly"]) == 4
            @test haskey(t2["calibration"], "reference_forecasts")
            @test haskey(t2["calibration"], "negative_controls")
        end

        @testset "Constant-Rt continuation conjugate baseline and collective relative scores" begin
            t2_dir = joinpath(fixtures_dir, "reference", "tier2")
            for (id, ref_name) in (
                    ("F1_turning_point_widening", "damped_ar1_renewal"),
                    (
                        "F2_realtime_truncated_forecast",
                        "truncation_adjusted_renewal",
                    ),
                    ("F3_overdispersed_horizons", "nb2_renewal"),
                )
                t2 = JSON.parse(read(joinpath(t2_dir, "$id.json"), String))
                cb = t2["calibration"]["conjugate_baseline"]
                base = cb["constant_r_continuation"]
                for metric in (
                        "weekly_nat_crps",
                        "weekly_log1p_crps",
                        "weekly_nat_wis",
                        "weekly_log1p_wis",
                        "weekly_log1p_es",
                        "weekly_log1p_vs",
                        "daily_log1p_crps",
                    )
                    @test haskey(base, metric)
                    @test Float64(base[metric]) > 0.0
                end
                rel = cb["collective_relative_scores"][ref_name]
                @test Float64(rel["weekly_log1p_crps_ratio"]) < 1.0
                @test Float64(rel["daily_log1p_crps_ratio"]) < 1.0
                @test Float64(rel["weekly_log1p_wis_ratio"]) < 1.0
            end
        end

        # Verify key Tier 2 negative-control separations across F1, F2, F3.
        f1 = JSON.parse(
            read(
                joinpath(
                    fixtures_dir,
                    "reference",
                    "tier2",
                    "F1_turning_point_widening.json"
                ),
                String,
            )
        )
        ref1 = f1["calibration"]["reference_forecasts"]["damped_ar1_renewal"]
        neg1_controls = f1["calibration"]["negative_controls"]
        neg1 = neg1_controls["constant_growth_no_widening"]
        @test ref1["width_ratio_w4_over_w1"] >= 1.5
        @test ref1["weekly_log1p_crps"] < neg1["weekly_log1p_crps"] * 0.5
        @test ref1["cov90_weekly"] >= 0.75
        @test neg1["cov90_weekly"] <= 0.25

        f2 = JSON.parse(
            read(
                joinpath(
                    fixtures_dir,
                    "reference",
                    "tier2",
                    "F2_realtime_truncated_forecast.json"
                ),
                String,
            )
        )
        ref2_forecasts = f2["calibration"]["reference_forecasts"]
        ref2 = ref2_forecasts["truncation_adjusted_renewal"]
        neg2_controls = f2["calibration"]["negative_controls"]
        neg2 = neg2_controls["naive_untruncated_extrapolation"]
        @test ref2["weekly_log1p_crps"] < neg2["weekly_log1p_crps"] * 0.4
        @test ref2["cov90_weekly"] >= 0.75
        @test neg2["cov90_weekly"] == 0.0

        f3 = JSON.parse(
            read(
                joinpath(
                    fixtures_dir,
                    "reference",
                    "tier2",
                    "F3_overdispersed_horizons.json"
                ),
                String,
            )
        )
        ref3 = f3["calibration"]["reference_forecasts"]["nb2_renewal"]
        neg3_controls = f3["calibration"]["negative_controls"]
        neg3_pois = neg3_controls["poisson_underdispersed"]
        neg3_indep = neg3_controls["independent_horizon_marginals"]
        @test ref3["cov90_daily"] >= 0.8
        @test neg3_pois["cov90_daily"] < 0.6
        @test ref3["daily_log1p_crps"] < neg3_pois["daily_log1p_crps"]
        # Shuffled-horizon marginals tie marginal CRPS while degrading
        # variogram score.
        @test isapprox(
            ref3["weekly_log1p_crps"],
            neg3_indep["weekly_log1p_crps"];
            atol = 1.0e-8
        )
        @test ref3["weekly_log1p_vs"] < neg3_indep["weekly_log1p_vs"]
    end

    @testset "Tier 1 off-truth perturbations fail decisively" begin
        mod = EpiAwareSkills.EpidemicForecastingFixtures
        scenarios = mod._build_scenarios()
        for idx in (1, 2, 3)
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
                fa = FU.renewal_forward(ra, seed_hist, gi_k, w_k)
                fb = FU.renewal_forward(rb, seed_hist, gi_k, w_k)
                mu_a = comp_k === nothing ? fa.mu_t[1:s.T_obs] :
                    fa.mu_t[1:s.T_obs] .* comp_k
                mu_b = comp_k === nothing ? fb.mu_t[1:s.T_obs] :
                    fb.mu_t[1:s.T_obs] .* comp_k
                phi_use = inv_nb ? (1.0 / phi_a) : phi_a
                la = sum(
                    mod.logpdf(FU.nb2(mu_a[t], phi_use), sim.y_obs[t])
                        for t in 1:s.T_obs
                )
                lb = sum(
                    mod.logpdf(FU.nb2(mu_b[t], phi_use), sim.y_obs[t])
                        for t in 1:s.T_obs
                )
                return la - lb
            end

            @test isapprox(
                eval_dll(sim.gi, sim.w, sim.comp_obs),
                dll_ref;
                rtol = 1.0e-5
            )

            gi_lag0 = vcat(0.05, 0.95 .* sim.gi[1:(end - 1)])
            @test abs(
                eval_dll(gi_lag0, sim.w, sim.comp_obs) - dll_ref
            ) / abs(dll_ref) > 0.01
            @test abs(
                eval_dll(sim.gi, sim.w, sim.comp_obs; inv_nb = true) - dll_ref
            ) /
                abs(dll_ref) > 0.5
            if sim.comp_obs !== nothing
                @test abs(
                    eval_dll(sim.gi, sim.w, nothing) - dll_ref
                ) / abs(dll_ref) > 0.05
            end
        end
    end
end
