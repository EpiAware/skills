@testitem "nowcasting skill structure, frontmatter, and links" tags = [:skills] begin
    using EpiAwareSkills: lint_skills_repo
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    res = lint_skills_repo(root)
    @test res.ok
    @test isempty(res.errors)
    @test "nowcasting" in res.checked_skills

    skill_dir = joinpath(root, "skills", "nowcasting")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)
    @test length(readlines(skill_md)) <= 50

    content = read(skill_md, String)
    fm_match = match(r"\A---\n(.*?)\n---\n"s, content)
    @test fm_match !== nothing
    frontmatter = fm_match.captures[1]

    @test occursin(r"^name:\s*nowcasting$"m, frontmatter)
    @test occursin(r"^license:\s*MIT$"m, frontmatter)
    @test occursin(r"Do not use"i, frontmatter)
    @test !occursin(r"^disable-model-invocation:"m, frontmatter)
    @test !occursin(r"^user-invocable:"m, frontmatter)

    expected_refs = Set(
        [
            "references/01-scope-and-audit.md",
            "references/02-specification-and-scaling.md",
            "references/03-verify-canonical.md",
            "references/04-fit-and-diagnose.md",
            "references/05-report-and-handoff.md",
            "references/nowcasting-checklist.md",
            "references/nowcasting-pitfalls.md",
            "references/handoff-contracts.md",
        ]
    )

    linked_files = Set{String}()
    for m in eachmatch(r"\]\((references/[^)]+)\)", content)
        rel = m.captures[1]
        push!(linked_files, rel)
        @test isfile(joinpath(skill_dir, rel))
        @test count(==('/'), rel) == 1
    end
    @test linked_files == expected_refs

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
        @test length(readlines(stage_path)) <= 80
    end

    # Opt-in EpiAware routing points to standalone epiaware-packages skill.
    @test !isfile(joinpath(refs_dir, "epiaware-tools.md"))
    spec_text = read(joinpath(refs_dir, "02-specification-and-scaling.md"), String)
    verify_text = read(joinpath(refs_dir, "03-verify-canonical.md"), String)
    fit_text = read(joinpath(refs_dir, "04-fit-and-diagnose.md"), String)
    @test occursin("epiaware-packages", spec_text)
    @test occursin("epiaware-packages", fit_text)

    # Conjugate Gamma-Poisson baseline, discrete-hazard framing, and literature DOIs.
    for f in readdir(refs_dir)
        endswith(f, ".md") || continue
        @test !occursin(r"baselinenowcast"i, read(joinpath(refs_dir, f), String))
    end
    for tok in (
            "10.2307/3315826",
            "10.1111/biom.12194",
            "10.1002/bimj.202000112",
            "10.1371/journal.pcbi.1012021",
            "10.1371/journal.pcbi.1011394",
            "NegativeBinomial",
        )
        @test occursin(tok, spec_text)
    end
    @test occursin("stationary_conjugate_baseline", verify_text)
    @test occursin("2612.07524", verify_text)
    @test occursin("conjugate", lowercase(fit_text))

    for (r, _, files) in walkdir(skill_dir)
        if r != skill_dir
            @test !("SKILL.md" in files)
        end
    end
end

@testitem "nowcasting fixtures deterministic parity, Tier 1, and Tier 2" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills, verify_sha256sums
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    fixtures_dir = joinpath(root, "skills", "nowcasting", "assets", "fixtures")
    sums_file = joinpath(fixtures_dir, "SHA256SUMS")

    @test isfile(joinpath(fixtures_dir, "README.md"))
    @test isempty(verify_sha256sums(sums_file))

    # Pin SHA-256 of SHA256SUMS itself in SKILL.md to detect tampering with both.
    sums_digest = EpiAwareSkills.bytes2hex(EpiAwareSkills.sha256(read(sums_file)))
    skill_text = read(joinpath(root, "skills", "nowcasting", "SKILL.md"), String)
    @test occursin(sums_digest, skill_text)

    # Assert zero fixture truth parameter or seed leaks outside reference/tier2/.
    non_tier2_files = String[
        joinpath(root, "skills", "nowcasting", "SKILL.md"),
        joinpath(fixtures_dir, "README.md"),
        joinpath(fixtures_dir, "data", "manifest.json"),
        joinpath(fixtures_dir, "reference", "tier1", "tier1_checks.json"),
    ]
    for f in readdir(joinpath(root, "skills", "nowcasting", "references"))
        endswith(f, ".md") &&
            push!(non_tier2_files, joinpath(root, "skills", "nowcasting", "references", f))
    end
    for path in non_tier2_files
        txt = read(path, String)
        for leaked in ("Gamma(1.05", "1.50", "1.32", "-1.4", "1006", "6007", "11005")
            @test !occursin(leaked, txt)
        end
    end

    function _json_approx_equal(
            a, b; rtol::Float64 = 1.0e-5, atol::Float64 = 1.0e-6, exact_ints::Bool = false
        )
        if a isa AbstractDict && b isa AbstractDict
            keys(a) == keys(b) || return false
            return all(
                k -> _json_approx_equal(
                    a[k], b[k]; rtol = rtol, atol = atol, exact_ints = exact_ints
                ),
                keys(a),
            )
        elseif a isa AbstractVector && b isa AbstractVector
            length(a) == length(b) || return false
            return all(
                i -> _json_approx_equal(
                    a[i], b[i]; rtol = rtol, atol = atol, exact_ints = exact_ints
                ),
                eachindex(a),
            )
        elseif a isa Bool || b isa Bool
            return a === b
        elseif exact_ints && a isa Integer && b isa Integer
            return a == b
        elseif a isa Real && b isa Real
            return isapprox(Float64(a), Float64(b); rtol = rtol, atol = atol)
        end
        return a == b
    end

    function _tier2_json_approx_equal(a, b)
        (a isa AbstractDict && b isa AbstractDict) || return false
        keys(a) == keys(b) || return false
        stochastic_keys = ("reference_estimators", "negative_controls")
        baseline_exact_keys = (
            "description",
            "prior_shape",
            "prior_rate",
            "delay_pmf_est",
            "exact_active_q05",
            "exact_active_median",
            "exact_active_q95",
            "active_completeness_est",
            "max_abs_completeness_err",
            "n_active_days",
        )
        return all(keys(a)) do k
            if k in stochastic_keys
                _json_approx_equal(a[k], b[k]; rtol = 2.0e-2, atol = 5.0e-3)
            elseif k == "stationary_conjugate_baseline"
                ba, bb = a[k], b[k]
                (ba isa AbstractDict && bb isa AbstractDict && keys(ba) == keys(bb)) ||
                    return false
                all(keys(ba)) do bk
                    if bk in baseline_exact_keys
                        _json_approx_equal(
                            ba[bk], bb[bk]; rtol = 1.0e-8, atol = 1.0e-10, exact_ints = true
                        )
                    else
                        _json_approx_equal(ba[bk], bb[bk]; rtol = 2.0e-2, atol = 5.0e-3)
                    end
                end
            else
                _json_approx_equal(
                    a[k], b[k]; rtol = 1.0e-8, atol = 1.0e-10, exact_ints = true
                )
            end
        end
    end

    # Guard against loose tolerance leaking outside stochastic Tier 2 blocks.
    sample_t2 = Dict{String, Any}(
        "tier2_pass_criteria" => Dict{String, Any}("max_mean_wis" => 56.0),
        "completeness_active" => [0.5, 0.25],
        "held_out_completed_counts_active" => [100, 200],
        "stationary_conjugate_baseline" => Dict{String, Any}(
            "exact_active_median" => [150.0, 210.0],
            "mean_wis" => 35.0,
        ),
        "reference_estimators" =>
            Dict{String, Any}("oracle" => Dict{String, Any}("mean_wis" => 25.0)),
        "negative_controls" =>
            Dict{String, Any}("naive" => Dict{String, Any}("mean_wis" => 100.0)),
    )
    @test _tier2_json_approx_equal(sample_t2, deepcopy(sample_t2))
    let drift_criteria = deepcopy(sample_t2)
        drift_criteria["tier2_pass_criteria"]["max_mean_wis"] = 56.5
        @test !_tier2_json_approx_equal(sample_t2, drift_criteria)
    end
    let drift_comp = deepcopy(sample_t2)
        drift_comp["completeness_active"][1] = 0.505
        @test !_tier2_json_approx_equal(sample_t2, drift_comp)
    end
    let drift_held_out = deepcopy(sample_t2)
        drift_held_out["held_out_completed_counts_active"][1] = 101
        @test !_tier2_json_approx_equal(sample_t2, drift_held_out)
    end
    let drift_base_exact = deepcopy(sample_t2)
        drift_base_exact["stationary_conjugate_baseline"]["exact_active_median"][1] = 151.0
        @test !_tier2_json_approx_equal(sample_t2, drift_base_exact)
    end
    let stochastic_ok = deepcopy(sample_t2)
        stochastic_ok["stationary_conjugate_baseline"]["mean_wis"] = 35.3
        stochastic_ok["reference_estimators"]["oracle"]["mean_wis"] = 25.25
        stochastic_ok["negative_controls"]["naive"]["mean_wis"] = 101.0
        @test _tier2_json_approx_equal(sample_t2, stochastic_ok)
    end
    let ref_too_far = deepcopy(sample_t2)
        ref_too_far["reference_estimators"]["oracle"]["mean_wis"] = 27.0
        @test !_tier2_json_approx_equal(sample_t2, ref_too_far)
    end
    let neg_too_far = deepcopy(sample_t2)
        neg_too_far["negative_controls"]["naive"]["mean_wis"] = 105.0
        @test !_tier2_json_approx_equal(sample_t2, neg_too_far)
    end

    NF = EpiAwareSkills.NowcastingFixtures
    mktempdir() do tmp
        res = NF.generate_nowcasting_fixtures(tmp; write_sums = false)

        rel_files = (
            joinpath("data", "manifest.json"),
            joinpath("data", "N1_stationary_overdispersed.csv"),
            joinpath("data", "N2_report_day_of_week.csv"),
            joinpath("data", "N3_time_varying_delay.csv"),
            joinpath("reference", "tier1", "tier1_checks.json"),
            joinpath("reference", "tier2", "N1_stationary_overdispersed.json"),
            joinpath("reference", "tier2", "N2_report_day_of_week.json"),
            joinpath("reference", "tier2", "N3_time_varying_delay.json"),
        )
        for rel in rel_files
            committed = joinpath(fixtures_dir, rel)
            regenerated = joinpath(tmp, rel)
            @test isfile(committed)
            if endswith(rel, ".json")
                committed_json = EpiAwareSkills.JSON.parse(read(committed, String))
                regenerated_json = EpiAwareSkills.JSON.parse(read(regenerated, String))
                is_tier2 = startswith(replace(rel, '\\' => '/'), "reference/tier2/")
                if is_tier2
                    @test _tier2_json_approx_equal(committed_json, regenerated_json)
                else
                    @test _json_approx_equal(
                        committed_json, regenerated_json; rtol = 1.0e-5, atol = 1.0e-6
                    )
                end
            else
                @test read(committed, String) == read(regenerated, String)
            end
        end

        # Verify Tier 1a completeness consistency and toy chain-ladder separation.
        t1 = EpiAwareSkills.JSON.parse(
            read(joinpath(fixtures_dir, "reference", "tier1", "tier1_checks.json"), String)
        )
        stat_w = Float64.(t1["tier1a_completeness"]["stationary_off_truth"]["pmf_d0_to_D"])
        stat_F = Float64.(
            t1["tier1a_completeness"]["stationary_off_truth"]["completeness_by_horizon_0_to_D"]
        )
        @test isapprox(sum(stat_w), 1.0; atol = 1.0e-12)
        @test maximum(abs.(cumsum(stat_w) .- stat_F)) < 1.0e-12

        toy = t1["tier1a_completeness"]["conditioned_chain_ladder_toy"]
        exact_cl = Float64.(toy["exact_conditioned_pmf"])
        raw_cl = Float64.(toy["buggy_raw_colsum_pmf"])
        @test isapprox(sum(exact_cl), 1.0; atol = 1.0e-12)
        @test raw_cl[1] - exact_cl[1] > 0.08

        # Verify Tier 1a off-truth conjugate Gamma-Poisson predictive quantiles.
        @test haskey(t1["tier1a_completeness"], "stationary_conjugate_off_truth")
        conj_t1 = t1["tier1a_completeness"]["stationary_conjugate_off_truth"]
        @test Float64(conj_t1["prior_shape"]) == 1.0
        @test Float64(conj_t1["prior_rate"]) == 0.01
        @test length(conj_t1["exact_q50"]) == length(conj_t1["observed_to_date"])
        @test all(
            Float64.(conj_t1["exact_q05"]) .>= Float64.(conj_t1["observed_to_date"])
        )

        # Verify Tier 1b off-truth delta log-likelihoods are finite and non-trivial.
        t1b = t1["tier1b_observed_triangle_likelihood"]
        @test Int(t1b["n_observed_cells"]) == 525
        @test isfinite(Float64(t1b["poisson_delta_ll_a_minus_b"]))
        @test isfinite(Float64(t1b["nb2_cellwise_delta_ll_a_minus_b"]))
        @test abs(Float64(t1b["nb2_cellwise_delta_ll_a_minus_b"])) > 1.0

        # Verify pre-computed stationary conjugate baseline, ScoringRules.jl
        # metrics on natural and log1p scales, and collective relative score gates.
        score_keys = (
            "mean_wis",
            "mean_log1p_wis",
            "mean_crps",
            "mean_log1p_crps",
            "energy_score",
            "energy_score_log1p",
            "variogram_score",
            "variogram_score_log1p",
        )
        for fname in (
                "N1_stationary_overdispersed.json",
                "N2_report_day_of_week.json",
                "N3_time_varying_delay.json",
            )
            t2 = EpiAwareSkills.JSON.parse(
                read(joinpath(fixtures_dir, "reference", "tier2", fname), String)
            )
            @test haskey(t2, "stationary_conjugate_baseline")
            base = t2["stationary_conjugate_baseline"]
            for k in score_keys
                @test haskey(base, k)
                @test isfinite(Float64(base[k]))
            end
            for k in ("exact_active_q05", "exact_active_median", "exact_active_q95")
                @test haskey(base, k)
                @test length(base[k]) == length(t2["active_dates"])
            end
            @test haskey(t2["tier2_pass_criteria"], "max_rel_mean_wis")
            @test haskey(t2["tier2_pass_criteria"], "max_rel_mean_crps")
        end

        # Verify all valid reference estimators pass (including collective
        # relative score gates vs stationary conjugate baseline) and all
        # negative controls fail both with and without explicit completeness F_s.
        for block in (res.n1, res.n2, res.n3)
            @test !NF.passes_tier2(
                block.baseline, block.rules; check_explicit_F = true, baseline = block.baseline
            )
            for (_, summary) in block.refs
                for k in score_keys
                    @test haskey(summary, k)
                    @test isfinite(Float64(summary[k]))
                end
                @test Float64(summary["mean_wis"]) < Float64(block.baseline["mean_wis"])
                @test Float64(summary["mean_crps"]) < Float64(block.baseline["mean_crps"])
                @test NF.passes_tier2(
                    summary, block.rules; check_explicit_F = true, baseline = block.baseline
                )
                @test NF.passes_tier2(
                    summary, block.rules; check_explicit_F = false, baseline = block.baseline
                )
            end
            for (_, summary) in block.bugs
                @test !NF.passes_tier2(
                    summary, block.rules; check_explicit_F = true, baseline = block.baseline
                )
                @test !NF.passes_tier2(
                    summary, block.rules; check_explicit_F = false, baseline = block.baseline
                )
            end
        end
    end
end
