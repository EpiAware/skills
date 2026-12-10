@testitem "linelist-data-audit skill structure and progressive disclosure" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "linelist-data-audit")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    fm = EpiAwareSkills._parse_frontmatter(read(skill_md, String))
    @test fm !== nothing
    @test occursin(r"Do not use"i, get(fm, "description", ""))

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

@testitem "linelist-data-audit fixtures, checksums, parity, and invariants" tags = [:fixtures] setup = [SkillTestHelpers] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "linelist-data-audit")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    @test isfile(joinpath(fixtures_dir, "README.md"))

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
        SkillTestHelpers.assert_fixture_parity(
            EpiAwareSkills.LinelistDataAuditFixtures,
            fixtures_dir;
            rtol = 1.0e-10,
            atol = 1.0e-12,
        )
    end

    @testset "Zero ground-truth metric leaks outside tier2" begin
        leak_probes = String[
            string(round(t2_l2["expected_counts"]["heaped_weekday_chi2"]; digits = 2)),
            string(round(t2_l3["expected_metrics"]["complete_case_relative_bias"]; digits = 4)),
            string(round(t2_l3["expected_metrics"]["mean_delay_complete_cases_only"]; digits = 4)),
        ]
        SkillTestHelpers.assert_no_truth_leaks(
            skill_dir, leak_probes; include_tier1 = true
        )
    end
end
