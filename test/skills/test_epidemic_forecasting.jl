@testitem "epidemic-forecasting skill, fixtures, Tier 1 invariants, and parity" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills, verify_sha256sums
    using Test: @test, @testset

    const JSON = EpiAwareSkills.JSON
    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "epidemic-forecasting")
    refs_dir = joinpath(skill_dir, "references")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")

    function _json_approx_equal(a, b; rtol::Float64 = 1.0e-5, atol::Float64 = 1.0e-6)
        if a isa AbstractDict && b isa AbstractDict
            keys(a) == keys(b) || return false
            return all(
                k -> _json_approx_equal(a[k], b[k]; rtol = rtol, atol = atol),
                keys(a),
            )
        elseif a isa AbstractVector && b isa AbstractVector
            length(a) == length(b) || return false
            return all(
                i -> _json_approx_equal(a[i], b[i]; rtol = rtol, atol = atol),
                eachindex(a),
            )
        elseif !(a isa Bool) && !(b isa Bool) && a isa Real && b isa Real
            return isapprox(Float64(a), Float64(b); rtol = rtol, atol = atol)
        end
        return a == b
    end

    @testset "Skill structure, L1 budgets, and reference links" begin
        skill_md = joinpath(skill_dir, "SKILL.md")
        @test isfile(skill_md)
        router_text = read(skill_md, String)
        router_lines = split(chomp(router_text), '\n')
        @test length(router_lines) <= 50

        fm_match = match(r"\A---\n(.*?)\n---\n"s, router_text)
        @test fm_match !== nothing
        frontmatter = String(fm_match.captures[1])
        @test occursin(r"^name:\s*epidemic-forecasting$"m, frontmatter)
        @test occursin(r"^license:\s*MIT$"m, frontmatter)
        @test occursin(r"Do not use"i, frontmatter)
        @test !occursin(r"^disable-model-invocation:"m, frontmatter)
        @test !occursin(r"^user-invocable:"m, frontmatter)

        desc_match = match(r"description:\s*>?-?\s*\n?(.+?)(?=\n[a-z_-]+:|\z)"s, frontmatter)
        @test desc_match !== nothing
        desc_flat = replace(strip(String(desc_match.captures[1])), r"\s+" => " ")
        @test length(desc_flat) <= 650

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

        linked_refs = Set{String}()
        for m in eachmatch(r"\]\((references/[^)]+)\)", router_text)
            rel = String(m.captures[1])
            push!(linked_refs, rel)
            @test isfile(joinpath(skill_dir, rel))
            @test count(==('/'), rel) == 1
        end
        @test linked_refs == expected_refs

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

        # Opt-in EpiAware routing points to standalone epiaware-packages skill.
        epiaware_url = "https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages"
        for stage_file in ("02-specification-and-scaling.md", "04-fit-and-diagnose.md")
            txt = read(joinpath(refs_dir, stage_file), String)
            @test occursin("`epiaware-packages`", txt)
            @test occursin(epiaware_url, txt)
        end

        # Literature DOI signposts from Issue #44 appear across stages.
        corpus = join(
            [read(joinpath(refs_dir, f), String) for f in sort(readdir(refs_dir))], "\n"
        )
        for doi in (
                "10.1371/journal.pcbi.1006785",
                "10.12688/wellcomeopenres.16006.2",
                "10.1073/pnas.2113561119",
                "10.7554/eLife.81916",
                "10.1186/s12916-022-02271-x",
                "10.1371/journal.pcbi.1011393",
                "2612.07524",
            )
            @test occursin(doi, corpus)
        end

        # Handoff to forecast-evaluation uses shared quantile grid and joint draws.
        stage5 = read(joinpath(refs_dir, "05-report-and-handoff.md"), String)
        @test occursin("0.01, 0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99", stage5)
        @test occursin("origin_date,reference_date,horizon,draw_id,value", stage5)
        @test occursin("`forecast-evaluation`", stage5)
    end

    @testset "SHA256SUMS pin, integrity, and deterministic regeneration parity" begin
        @test isdefined(EpiAwareSkills, :EpidemicForecastingFixtures)
        mod = EpiAwareSkills.EpidemicForecastingFixtures
        @test isdefined(mod, :generate_epidemic_forecasting_fixtures)

        sums_path = joinpath(fixtures_dir, "SHA256SUMS")
        @test isfile(sums_path)
        @test isempty(verify_sha256sums(sums_path))

        sums_digest = bytes2hex(EpiAwareSkills.sha256(read(sums_path)))
        skill_text = read(joinpath(skill_dir, "SKILL.md"), String)
        @test occursin(sums_digest, skill_text)

        mktempdir() do tmp
            cp(joinpath(fixtures_dir, "README.md"), joinpath(tmp, "README.md"))
            mod.generate_epidemic_forecasting_fixtures(tmp)
            @test isempty(verify_sha256sums(joinpath(tmp, "SHA256SUMS")))

            for (dir, _, files) in walkdir(fixtures_dir)
                for name in files
                    name == "SHA256SUMS" && continue
                    src_file = joinpath(dir, name)
                    rel = replace(relpath(src_file, fixtures_dir), '\\' => '/')
                    gen_file = joinpath(tmp, rel)
                    @test isfile(gen_file)
                    if endswith(name, ".json")
                        @test _json_approx_equal(
                            JSON.parse(read(src_file, String)),
                            JSON.parse(read(gen_file, String)),
                        )
                    else
                        @test read(src_file) == read(gen_file)
                    end
                end
            end
        end
    end

    @testset "Zero Tier 2 truth or future counts leak outside reference/tier2" begin
        mod = EpiAwareSkills.EpidemicForecastingFixtures
        scenarios = mod._build_scenarios()
        @test length(scenarios) == 3

        # Collect distinctive non-trivial truth tokens to guard against leaks.
        truth_tokens = String["1.35", "0.85", "1.25", "1.15", "phi = 5", "phi=5", "phi = 25"]
        for (dir, _, files) in walkdir(skill_dir)
            for name in files
                path = joinpath(dir, name)
                rel = replace(relpath(path, skill_dir), '\\' => '/')
                startswith(rel, "assets/fixtures/reference/tier2/") && continue
                endswith(rel, ".csv") && continue
                endswith(rel, "SHA256SUMS") && continue
                (endswith(rel, ".md") || rel == "assets/fixtures/data/manifest.json") ||
                    continue
                content = read(path, String)
                for tok in truth_tokens
                    pat = replace(tok, "." => "\\.")
                    @test !occursin(Regex("(?<![0-9.])" * pat * "(?![0-9])"), content)
                end
            end
        end
    end

    @testset "Manifest conventions, CSV schema, Tier 1, and Tier 2 invariants" begin
        manifest = JSON.parse(read(joinpath(fixtures_dir, "data", "manifest.json"), String))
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
            # Observable CSV strictly ends at origin T_obs (zero future leakage).
            @test length(csv_lines) == entry["T_obs"] + 1

            gi = Float64.(entry["gi_pmf_lag1"])
            w = Float64.(entry["obs_delay_pmf_lag0"])
            @test isapprox(sum(gi), 1.0; atol = 1.0e-5)
            @test isapprox(sum(w), 1.0; atol = 1.0e-5)
            @test first(w) > 0.0

            t1 = JSON.parse(
                read(joinpath(fixtures_dir, "reference", "tier1", "$id.json"), String)
            )
            @test t1["contains_truth"] === false
            @test t1["binding_check"] == "delta_loglik"
            @test length(t1["trajectories"]["a"]["mu_t"]) == entry["T_obs"] + entry["H"]
            ll_a = Float64(t1["trajectories"]["a"]["loglik_obs"])
            ll_b = Float64(t1["trajectories"]["b"]["loglik_obs"])
            ll_c = Float64(t1["trajectories"]["c"]["loglik_obs"])
            @test isapprox(t1["delta_loglik"]["a_minus_b"], ll_a - ll_b; atol = 1.0e-4)
            @test isapprox(t1["delta_loglik"]["a_minus_c"], ll_a - ll_c; atol = 1.0e-4)

            t2 = JSON.parse(
                read(joinpath(fixtures_dir, "reference", "tier2", "$id.json"), String)
            )
            @test length(t2["truth"]["y_future_daily"]) == entry["H"]
            @test length(t2["truth"]["y_future_weekly"]) == 4
            @test haskey(t2["calibration"], "reference_forecasts")
            @test haskey(t2["calibration"], "negative_controls")
        end

        # Verify key Tier 2 negative-control separations across F1, F2, F3.
        f1 = JSON.parse(
            read(
                joinpath(fixtures_dir, "reference", "tier2", "F1_turning_point_widening.json"),
                String,
            )
        )
        ref1 = f1["calibration"]["reference_forecasts"]["damped_ar1_renewal"]
        neg1 = f1["calibration"]["negative_controls"]["constant_growth_no_widening"]
        @test ref1["width_ratio_w4_over_w1"] >= 1.5
        @test ref1["weekly_log1p_crps"] < neg1["weekly_log1p_crps"] * 0.5
        @test ref1["cov90_weekly"] >= 0.75
        @test neg1["cov90_weekly"] <= 0.25

        f2 = JSON.parse(
            read(
                joinpath(
                    fixtures_dir, "reference", "tier2", "F2_realtime_truncated_forecast.json"
                ),
                String,
            )
        )
        ref2 = f2["calibration"]["reference_forecasts"]["truncation_adjusted_renewal"]
        neg2 = f2["calibration"]["negative_controls"]["naive_untruncated_extrapolation"]
        @test ref2["weekly_log1p_crps"] < neg2["weekly_log1p_crps"] * 0.4
        @test ref2["cov90_weekly"] >= 0.75
        @test neg2["cov90_weekly"] == 0.0

        f3 = JSON.parse(
            read(
                joinpath(fixtures_dir, "reference", "tier2", "F3_overdispersed_horizons.json"),
                String,
            )
        )
        ref3 = f3["calibration"]["reference_forecasts"]["nb2_renewal"]
        neg3_pois = f3["calibration"]["negative_controls"]["poisson_underdispersed"]
        neg3_indep = f3["calibration"]["negative_controls"]["independent_horizon_marginals"]
        @test ref3["cov90_daily"] >= 0.8
        @test neg3_pois["cov90_daily"] < 0.6
        @test ref3["weekly_log1p_crps"] < neg3_pois["weekly_log1p_crps"]
        # Shuffled-horizon marginals tie marginal CRPS while degrading variogram score.
        @test isapprox(
            ref3["weekly_log1p_crps"], neg3_indep["weekly_log1p_crps"]; atol = 1.0e-8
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
                read(joinpath(fixtures_dir, "reference", "tier1", "$(s.id).json"), String)
            )
            seed_hist = Float64.(t1["seed_history_oldest_first"])
            ra = Float64.(t1["trajectories"]["a"]["R"])
            rb = Float64.(t1["trajectories"]["b"]["R"])
            phi_a = Float64(t1["trajectories"]["a"]["phi"])
            dll_ref = Float64(t1["delta_loglik"]["a_minus_b"])

            eval_dll = (gi_k, w_k, comp_k; inv_nb = false) -> begin
                fa = mod._forward_from_history(
                    ra, seed_hist, gi_k, w_k; completeness_obs = comp_k, T_obs = s.T_obs
                )
                fb = mod._forward_from_history(
                    rb, seed_hist, gi_k, w_k; completeness_obs = comp_k, T_obs = s.T_obs
                )
                phi_use = inv_nb ? (1.0 / phi_a) : phi_a
                la = sum(mod._nb2_logpdf(sim.y_obs[t], fa.mu_obs[t], phi_use) for t in 1:s.T_obs)
                lb = sum(mod._nb2_logpdf(sim.y_obs[t], fb.mu_obs[t], phi_use) for t in 1:s.T_obs)
                return la - lb
            end

            @test isapprox(eval_dll(sim.gi, sim.w, sim.comp_obs), dll_ref; rtol = 1.0e-5)

            gi_lag0 = vcat(0.05, 0.95 .* sim.gi[1:(end - 1)])
            @test abs(eval_dll(gi_lag0, sim.w, sim.comp_obs) - dll_ref) / abs(dll_ref) > 0.05
            @test abs(eval_dll(sim.gi, sim.w, sim.comp_obs; inv_nb = true) - dll_ref) /
                abs(dll_ref) > 0.5
            if sim.comp_obs !== nothing
                @test abs(eval_dll(sim.gi, sim.w, nothing) - dll_ref) / abs(dll_ref) > 0.5
            end
        end
    end
end
