@testitem "closed-form conjugate baselines and collective-relative-score gates" tags = [:fixtures] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    const JSON = EpiAwareSkills.JSON
    root = pkgdir(EpiAwareSkills)
    skills_dir = joinpath(root, "skills")

    @testset "rt-estimation conjugate Gamma, BetaPrime, and quasi-Poisson baselines" begin
        rt_dir = joinpath(skills_dir, "rt-estimation")
        t2_dir = joinpath(rt_dir, "assets", "fixtures", "reference", "tier2")

        for id in (
                "R1_step_change_delayed",
                "R2_realtime_truncated",
                "R3_overdispersed_wave",
                "R4_dayofweek_reporting",
            )
            t2 = JSON.parse(read(joinpath(t2_dir, "$id.json"), String))
            cb = t2["calibration"]["conjugate_baselines"]
            @test haskey(cb, "conjugate_gamma_poisson")
            @test haskey(cb, "overdispersed_betaprime")
            @test haskey(cb, "quasi_poisson")
            @test haskey(cb, "collective_relative_score_gate")

            for key in ("conjugate_gamma_poisson", "overdispersed_betaprime", "quasi_poisson")
                entry = cb[key]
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
                    @test haskey(entry, metric)
                    @test Float64(entry[metric]) >= 0.0
                end
            end

            gate = cb["collective_relative_score_gate"]
            @test occursin("2612.07524", String(gate["rule"]))
            if id in ("R1_step_change_delayed", "R2_realtime_truncated", "R3_overdispersed_wave")
                @test Float64(gate["reference_rel_log1p_crps"]) < 1.0
                @test Float64(gate["reference_rel_log1p_wis"]) < 1.0
            end
        end

        rt_stage3 = read(
            joinpath(rt_dir, "references", "03-verify-canonical.md"), String
        )
        @test occursin("conjugate", lowercase(rt_stage3))
        @test occursin("10.1093/aje/kwt133", rt_stage3)
        @test occursin("10.1017/S0950268826101605", rt_stage3)
        @test occursin("2612.07524", rt_stage3)
    end

    @testset "epidemic-forecasting constant-Rt State/Resume/advance! baseline" begin
        ef_dir = joinpath(skills_dir, "epidemic-forecasting")
        t2_dir = joinpath(ef_dir, "assets", "fixtures", "reference", "tier2")

        for (id, ref_name) in (
                ("F1_turning_point_widening", "damped_ar1_renewal"),
                ("F2_realtime_truncated_forecast", "truncation_adjusted_renewal"),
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

        ef_stage3 = read(
            joinpath(ef_dir, "references", "03-verify-canonical.md"), String
        )
        @test occursin("constant_r_continuation", ef_stage3)
        @test occursin("collective relative score", lowercase(ef_stage3))
    end

    @testset "forecast-evaluation earn-your-complexity baseline gate" begin
        fe_dir = joinpath(skills_dir, "forecast-evaluation")
        fe_s3 = read(joinpath(fe_dir, "references", "03-verify-canonical.md"), String)
        fe_s4 = read(joinpath(fe_dir, "references", "04-score-and-compare.md"), String)
        @test length(readlines(joinpath(fe_dir, "references", "03-verify-canonical.md"))) <= 80
        @test length(readlines(joinpath(fe_dir, "references", "04-score-and-compare.md"))) <= 80

        for txt in (fe_s3, fe_s4)
            @test occursin(r"earn your complexity|baseline"i, txt)
            @test occursin(r"conjugate"i, txt)
            @test occursin(r"constant"i, txt)
        end
    end

    @testset "epiaware-packages ComposableRecurrences tutorial signposts" begin
        card_path = joinpath(
            skills_dir, "epiaware-packages", "references", "composable-recurrences.md"
        )
        @test length(readlines(card_path)) <= 25
        card = read(card_path, String)
        @test occursin("https://composablerecurrences.epiaware.org/dev/", card)
        for url in (
                "https://composablerecurrences.epiaware.org/dev/tutorials/delays-and-reporting/nowcasting.html",
                "https://composablerecurrences.epiaware.org/dev/tutorials/forecasting-and-fitting/conjugate-reproduction-number.html",
                "https://composablerecurrences.epiaware.org/dev/tutorials/forecasting-and-fitting/overdispersed-reproduction-number.html",
                "https://composablerecurrences.epiaware.org/dev/tutorials/forecasting-and-fitting/forecasting.html",
            )
            @test occursin(url, card)
        end
    end
end
