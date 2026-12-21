@testitem "Severity-estimation skill structure, fixtures, parity, and anti-hacking checks" tags = [:fixtures] setup = [SkillTestHelpers] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "severity-estimation")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    SEF = EpiAwareSkills.SeverityEstimationFixtures

    @testset "Skill structure, line budgets, and progressive disclosure" begin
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
                "references/severity-checklist.md",
                "references/severity-pitfalls.md",
            ]
        )
        refs_dir = joinpath(skill_dir, "references")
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
            p = joinpath(refs_dir, stage_file)
            @test isfile(p)
            @test length(readlines(p)) <= 80
        end

        # Opt-in EpiAware signposting in Stage 2.
        @test occursin(
            "epiaware-packages",
            read(joinpath(refs_dir, "02-specification-and-scaling.md"), String),
        )
    end

    @testset "Deterministic fixture regeneration parity, SHA256SUMS, and anti-hacking" begin
        function _s2_t2_approx_equal(a::AbstractDict, b::AbstractDict)::Bool
            Set(string.(keys(a))) == Set(string.(keys(b))) || return false
            for k in keys(a)
                sk = string(k)
                if sk == "reference_mle" || sk == "negative_controls"
                    SkillTestHelpers.json_approx_equal(
                        a[k], b[sk]; rtol = 1.0e-4, atol = 1.0e-6
                    ) || return false
                else
                    SkillTestHelpers.json_approx_equal(
                        a[k], b[sk]; rtol = 1.0e-12, atol = 1.0e-12
                    ) || return false
                end
            end
            return true
        end

        SkillTestHelpers.assert_fixture_parity(
            SEF,
            fixtures_dir;
            json_comparator = (rel, a, b) -> rel ==
                "reference/tier2/S2_competing_risks_linelist.json" ?
                _s2_t2_approx_equal(a, b) :
                SkillTestHelpers.json_approx_equal(
                    a,
                    b;
                    rtol = 1.0e-12,
                    atol = 1.0e-12
                ),
        )

        # Guard against loose Optim tolerance leaking outside S2 LBFGS blocks.
        s2_t2_raw = EpiAwareSkills.JSON.parse(
            read(
                joinpath(
                    fixtures_dir, "reference", "tier2",
                    "S2_competing_risks_linelist.json",
                ),
                String,
            )
        )
        let opt_drift = deepcopy(s2_t2_raw)
            opt_drift["reference_mle"]["se"] *= 1.0 + 1.0e-5
            @test _s2_t2_approx_equal(s2_t2_raw, opt_drift)
        end
        let det_drift = deepcopy(s2_t2_raw)
            det_drift["nonparametric_aalen_johansen_cif"] *= 1.0 + 1.0e-5
            @test !_s2_t2_approx_equal(s2_t2_raw, det_drift)
        end

        # Anti-hacking: data/manifest.json has zero ground-truth keys.
        manifest = EpiAwareSkills.JSON.parse(
            read(joinpath(fixtures_dir, "data", "manifest.json"), String)
        )
        @test length(manifest["fixtures"]) == 3
        fixture_ids = Set(string(f["id"]) for f in manifest["fixtures"])
        @test fixture_ids == Set(
            [
                "S1_growing_outbreak_aggregate",
                "S2_competing_risks_linelist",
                "S3_age_stratified_sparse",
            ]
        )

        # Tier 2 negative controls genuinely separate buggy methods from valid
        # estimators.
        s1_t2 = EpiAwareSkills.JSON.parse(
            read(
                joinpath(
                    fixtures_dir, "reference", "tier2",
                    "S1_growing_outbreak_aggregate.json",
                ),
                String,
            )
        )
        s1_negs = s1_t2["negative_controls"]
        @test Float64(
            s1_negs["naive_cumulative_D_over_C"]["z_vs_ref_mle"]
        ) < -5.0

        s2_t2 = EpiAwareSkills.JSON.parse(
            read(
                joinpath(
                    fixtures_dir, "reference", "tier2",
                    "S2_competing_risks_linelist.json",
                ),
                String,
            )
        )
        s2_negs = s2_t2["negative_controls"]
        @test Float64(
            s2_negs["naive_resolved_D_over_D_plus_R"]["z_vs_ref_mle"]
        ) > 4.0
        @test Float64(
            s2_negs["naive_cumulative_D_over_N"]["z_vs_ref_mle"]
        ) < -3.0

        s3_t2 = EpiAwareSkills.JSON.parse(
            read(
                joinpath(
                    fixtures_dir, "reference", "tier2",
                    "S3_age_stratified_sparse.json",
                ),
                String,
            )
        )
        s3_negs = s3_t2["negative_controls"]
        @test Float64(
            s3_negs["pooled_ignores_age"]["max_abs_err_vs_true"]
        ) > 0.1
        @test Float64(
            s3_negs["naive_unadjusted_70_plus"]["z_vs_ref_mle"]
        ) < -3.0
    end
end
