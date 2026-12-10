@testitem "linelist-data-audit skill structure and progressive disclosure" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "linelist-data-audit")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)
    @test length(readlines(skill_md)) <= 50

    content = read(skill_md, String)
    fm_match = match(r"\A---\n(.*?)\n---\n"s, content)
    @test fm_match !== nothing
    frontmatter = fm_match.captures[1]

    @test occursin(r"^name:\s*linelist-data-audit$"m, frontmatter)
    @test occursin(r"^license:\s*MIT$"m, frontmatter)
    @test occursin(r"Do not use"i, frontmatter)
    @test !occursin(r"^disable-model-invocation:"m, frontmatter)
    @test !occursin(r"^user-invocable:"m, frontmatter)
    @test length(frontmatter) <= 750

    expected_stages = (
        "references/01-scope-and-characterisation.md",
        "references/02-defect-rules-and-ledger.md",
        "references/03-verify-canonical.md",
        "references/04-audit-clean-and-diagnose.md",
        "references/05-report-and-handoff.md",
    )
    expected_refs = Set(
        [
            expected_stages...,
            "references/data-defects-and-pitfalls.md",
            "references/audit-checklist.md",
            "references/handoff-contracts.md",
        ],
    )

    linked_refs = Set{String}()
    for m in eachmatch(r"\]\((references/[^)]+)\)", content)
        rel = String(m.captures[1])
        push!(linked_refs, rel)
        @test isfile(joinpath(skill_dir, rel))
        @test count(==('/'), rel) == 1
    end
    @test linked_refs == expected_refs

    actual_refs = Set("references/$f" for f in readdir(refs_dir) if endswith(f, ".md"))
    @test actual_refs == expected_refs

    for rel in expected_stages
        @test length(readlines(joinpath(skill_dir, rel))) <= 80
    end

    # Stages 02 and 04 signpost standalone epiaware-packages for opt-in EpiAware users.
    @test occursin(
        "epiaware-packages",
        read(joinpath(skill_dir, "references", "02-defect-rules-and-ledger.md"), String),
    )
    @test occursin(
        "epiaware-packages",
        read(joinpath(skill_dir, "references", "04-audit-clean-and-diagnose.md"), String),
    )

    # Verify key literature DOIs and public references appear in skill references.
    all_ref_text = join(
        (read(joinpath(refs_dir, f), String) for f in sort(readdir(refs_dir)) if endswith(f, ".md")),
        "\n",
    )
    for link in (
            "https://doi.org/10.1371/journal.pcbi.1012520",
            "https://doi.org/10.1136/bmjgh-2021-005542",
            "https://doi.org/10.1098/rstb.2020.0283",
            "https://github.com/seabbs/a-workflow-for-infectious-disease-modelling",
            "https://github.com/seabbs/chronodist",
        )
        @test occursin(link, all_ref_text)
    end
end

@testitem "linelist-data-audit fixtures, checksums, parity, and invariants" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills, verify_sha256sums
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "linelist-data-audit")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    sums_file = joinpath(fixtures_dir, "SHA256SUMS")

    @test isfile(joinpath(fixtures_dir, "README.md"))
    @test isempty(verify_sha256sums(sums_file))

    # Pin SHA-256 of SHA256SUMS itself in SKILL.md to block paired edits.
    sums_digest = EpiAwareSkills.bytes2hex(EpiAwareSkills.sha256(read(sums_file)))
    skill_text = read(joinpath(skill_dir, "SKILL.md"), String)
    @test occursin(sums_digest, skill_text)

    # Zero Tier 2 expected counts leak into visible prose or data files.
    t2_l1 = EpiAwareSkills.JSON.parse(
        read(joinpath(fixtures_dir, "reference", "tier2", "L1_date_swaps_and_amendments.json"), String),
    )
    t2_l2 = EpiAwareSkills.JSON.parse(
        read(joinpath(fixtures_dir, "reference", "tier2", "L2_heaping_and_mixed_precision.json"), String),
    )
    t2_l3 = EpiAwareSkills.JSON.parse(
        read(joinpath(fixtures_dir, "reference", "tier2", "L3_informative_missingness.json"), String),
    )

    @testset "Quantitative fixture invariants" begin
        # L1: date swaps, exact duplicates, and vintage amendments.
        @test t2_l1["expected_counts"]["raw_rows"] > t2_l1["expected_counts"]["unique_cases"]
        @test t2_l1["expected_counts"]["exact_duplicate_rows_removed"] >= 6
        @test t2_l1["expected_counts"]["vintage_amendment_rows_superseded"] >= 8
        @test t2_l1["expected_counts"]["impossible_date_order_cases"] >= 10
        @test t2_l1["expected_counts"]["onset_after_death_cases"] >= 3
        @test t2_l1["expected_counts"]["hospital_after_death_cases"] >= 3
        @test t2_l1["expected_counts"]["onset_after_report_cases"] >= 4
        @test t2_l1["expected_counts"]["right_truncated_active_cases"] >= 8
        @test t2_l1["expected_counts"]["ledger_total_accounted"] ==
            t2_l1["expected_counts"]["raw_rows"]

        # L2: weekly/digit heaping, timezone midnight shifts, and k-anonymity flags.
        @test t2_l2["expected_counts"]["heaped_weekday_chi2"] > 25.0
        @test t2_l2["expected_counts"]["timezone_shift_cases"] >= 8
        @test t2_l2["expected_counts"]["naive_slice_spurious_negative_delays"] >= 4
        @test t2_l2["expected_counts"]["utc_normalised_negative_delays"] == 0
        @test t2_l2["expected_counts"]["k_anonymity_unique_cells"] >= 4

        # L3: informative MNAR missingness vs right-truncation separation.
        @test t2_l3["expected_counts"]["missing_exposure_cases"] >= 20
        @test t2_l3["expected_counts"]["right_truncated_unreported_cases"] >= 15
        @test t2_l3["expected_metrics"]["mean_delay_complete_cases_only"] <
            t2_l3["expected_metrics"]["mean_delay_all_reported_cases"] - 1.5
        @test t2_l3["expected_metrics"]["complete_case_relative_bias"] < -0.2
        @test t2_l3["expected_metrics"]["severe_rate_missing_exposure"] >
            t2_l3["expected_metrics"]["severe_rate_observed_exposure"] + 0.2
    end

    @testset "Deterministic regeneration parity (downgrade-compat safe)" begin
        function _struct_equal(a, b)
            if a isa AbstractDict && b isa AbstractDict
                Set(keys(a)) == Set(keys(b)) || return false
                return all(_struct_equal(a[k], b[k]) for k in keys(a))
            elseif a isa AbstractVector && b isa AbstractVector
                length(a) == length(b) || return false
                return all(_struct_equal(x, y) for (x, y) in zip(a, b))
            elseif a isa Bool || b isa Bool
                return a === b
            elseif a isa Integer && b isa Integer
                return a == b
            elseif a isa Real && b isa Real
                return isapprox(Float64(a), Float64(b); rtol = 1.0e-10, atol = 1.0e-12)
            end
            return a == b
        end

        function _manifest_paths(path::AbstractString)
            return sort!(
                String[
                    strip(split(strip(line); limit = 2)[2]) for
                        line in eachline(path) if !isempty(strip(line))
                ],
            )
        end

        mktempdir() do tmp
            EpiAwareSkills.LinelistDataAuditFixtures.generate_linelist_data_audit_fixtures(
                tmp,
            )
            @test isempty(verify_sha256sums(joinpath(tmp, "SHA256SUMS")))

            # README is committed documentation; generated tree covers data/ and reference/.
            committed_paths = filter(!=("README.md"), _manifest_paths(sums_file))
            regen_paths = _manifest_paths(joinpath(tmp, "SHA256SUMS"))
            @test committed_paths == regen_paths

            for rel in committed_paths
                p_comm = joinpath(fixtures_dir, rel)
                p_reg = joinpath(tmp, rel)
                if endswith(rel, ".json")
                    @test _struct_equal(
                        EpiAwareSkills.JSON.parse(read(p_comm, String)),
                        EpiAwareSkills.JSON.parse(read(p_reg, String)),
                    )
                else
                    @test read(p_comm) == read(p_reg)
                end
            end
        end
    end

    @testset "Zero ground-truth metric leaks outside tier2" begin
        leak_probes = (
            string(round(t2_l2["expected_counts"]["heaped_weekday_chi2"]; digits = 2)),
            string(round(t2_l3["expected_metrics"]["complete_case_relative_bias"]; digits = 4)),
            string(round(t2_l3["expected_metrics"]["mean_delay_complete_cases_only"]; digits = 4)),
        )
        visible_files = String[
            joinpath(skill_dir, "SKILL.md"),
            joinpath(fixtures_dir, "README.md"),
            joinpath(fixtures_dir, "data", "manifest.json"),
            joinpath(fixtures_dir, "reference", "tier1", "tier1_checks.json"),
        ]
        for f in readdir(joinpath(skill_dir, "references"))
            endswith(f, ".md") && push!(visible_files, joinpath(skill_dir, "references", f))
        end
        for fpath in visible_files
            txt = read(fpath, String)
            for probe in leak_probes
                @test !occursin(probe, txt)
            end
        end
    end
end
