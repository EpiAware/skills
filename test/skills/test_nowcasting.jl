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
    @test occursin(
        "epiaware-packages", read(joinpath(refs_dir, "02-specification-and-scaling.md"), String)
    )
    @test occursin(
        "epiaware-packages", read(joinpath(refs_dir, "04-fit-and-diagnose.md"), String)
    )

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
            if endswith(rel, ".json") && rel != joinpath("data", "manifest.json")
                is_tier2 = startswith(replace(rel, '\\' => '/'), "reference/tier2/")
                @test _json_approx_equal(
                    EpiAwareSkills.JSON.parse(read(committed, String)),
                    EpiAwareSkills.JSON.parse(read(regenerated, String));
                    rtol = is_tier2 ? 2.0e-2 : 1.0e-5,
                    atol = is_tier2 ? 5.0e-3 : 1.0e-6,
                )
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

        # Verify Tier 1b off-truth delta log-likelihoods are finite and non-trivial.
        t1b = t1["tier1b_observed_triangle_likelihood"]
        @test Int(t1b["n_observed_cells"]) == 525
        @test isfinite(Float64(t1b["poisson_delta_ll_a_minus_b"]))
        @test isfinite(Float64(t1b["nb2_cellwise_delta_ll_a_minus_b"]))
        @test abs(Float64(t1b["nb2_cellwise_delta_ll_a_minus_b"])) > 1.0

        # Verify all valid reference estimators pass and all negative controls fail
        # both with and without explicit completeness F_s.
        for block in (res.n1, res.n2, res.n3)
            for (_, summary) in block.refs
                @test NF.passes_tier2(summary, block.rules; check_explicit_F = true)
                @test NF.passes_tier2(summary, block.rules; check_explicit_F = false)
            end
            for (_, summary) in block.bugs
                @test !NF.passes_tier2(summary, block.rules; check_explicit_F = true)
                @test !NF.passes_tier2(summary, block.rules; check_explicit_F = false)
            end
        end
    end
end
