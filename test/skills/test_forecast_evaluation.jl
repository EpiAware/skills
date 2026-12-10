@testitem "forecast-evaluation skill structure and frontmatter" tags = [:skills] begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    res = lint_skills_repo(root)
    @test res.ok
    @test isempty(res.errors)
    @test "forecast-evaluation" in res.checked_skills

    skill_dir = joinpath(root, "skills", "forecast-evaluation")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)

    lines = readlines(skill_md)
    @test length(lines) <= 50

    content = read(skill_md, String)
    fm_match = match(r"\A---\n(.*?)\n---\n"s, content)
    @test fm_match !== nothing
    frontmatter = fm_match.captures[1]

    @test occursin(r"^name:\s*forecast-evaluation$"m, frontmatter)
    @test occursin(r"^license:\s*MIT$"m, frontmatter)
    @test occursin(r"^description:"m, frontmatter)
    @test occursin(r"Do not use"i, frontmatter)

    # Keep L1 frontmatter portable across agentskills.io, Gemini CLI, and Claude Code.
    @test !occursin(r"^disable-model-invocation:"m, frontmatter)
    @test !occursin(r"^user-invocable:"m, frontmatter)

    # Verify one-level-deep links and no nested SKILL.md files.
    linked_files = Set{String}()
    for m in eachmatch(r"\]\((references/[^)]+)\)", content)
        rel = m.captures[1]
        push!(linked_files, rel)
        @test isfile(joinpath(skill_dir, rel))
        @test count(==('/'), rel) == 1
    end

    expected_refs = Set(
        [
            "references/01-scope-and-audit.md",
            "references/02-visual-criticism-and-scaling.md",
            "references/03-verify-canonical.md",
            "references/04-score-and-diagnose.md",
            "references/05-report-and-handoff.md",
            "references/visualisation-checklist.md",
            "references/scoring-guide.md",
            "references/evaluation-checklist.md",
            "references/epiaware-tools.md",
        ]
    )
    @test linked_files == expected_refs

    actual_refs = Set(
        "references/$f" for f in readdir(refs_dir) if endswith(f, ".md")
    )
    @test actual_refs == expected_refs

    for (r, _, files) in walkdir(skill_dir)
        if r != skill_dir
            @test !("SKILL.md" in files)
        end
    end
end

@testitem "forecast-evaluation reference contracts and domain gates" tags = [:skills] begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "forecast-evaluation")
    refs_dir = joinpath(skill_dir, "references")

    skill_text = read(joinpath(skill_dir, "SKILL.md"), String)
    @test occursin("evaluation-analysis-log.md", skill_text)
    @test occursin("reference/tier2", skill_text)

    for fname in readdir(refs_dir)
        endswith(fname, ".md") || continue
        text = read(joinpath(refs_dir, fname), String)
        @test !startswith(text, "---\n")
        @test !occursin(r"^name:"m, text)
        @test !occursin(r"^description:"m, text)
    end

    vis_text = read(joinpath(refs_dir, "visualisation-checklist.md"), String)
    @test occursin("log(y + 1)", vis_text)
    @test occursin("as-of-origin", vis_text)
    @test occursin("matured", vis_text)
    @test occursin("Lerch", vis_text)
    @test occursin(r"forecaster.*dilemma"i, vis_text)
    @test occursin(r"model-dependent"i, vis_text)

    scoring_text = read(joinpath(refs_dir, "scoring-guide.md"), String)
    @test occursin("es", scoring_text)
    @test occursin("vs", scoring_text)
    @test occursin("crps", scoring_text)
    @test occursin("wis", scoring_text)
    @test occursin("log1p", scoring_text)
    @test occursin("EDF", scoring_text)
    @test occursin("fair", scoring_text)
    @test occursin("Czado", scoring_text)
    @test occursin("Funk", scoring_text)
    @test occursin("Pohle", scoring_text)
    @test occursin(r"average first.*normalise"i, scoring_text)
    @test occursin("block bootstrap", scoring_text)

    checklist_text = read(joinpath(refs_dir, "evaluation-checklist.md"), String)
    @test occursin("✅", checklist_text)
    @test occursin("🟡", checklist_text)
    @test occursin("❌", checklist_text)

    tools_text = read(joinpath(refs_dir, "epiaware-tools.md"), String)
    @test occursin("ScoringRules.jl", tools_text)
    @test occursin("julia-workflow", tools_text)

    handoff_text = read(joinpath(refs_dir, "05-report-and-handoff.md"), String)
    @test occursin("rt-estimation", handoff_text)
    @test occursin("nowcasting", handoff_text)
end

@testitem "forecast-evaluation fixture parity, properties, and Tier 1/2 checks" tags = [:skills] begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    fixtures_dir = joinpath(root, "skills", "forecast-evaluation", "assets", "fixtures")
    @test isdir(fixtures_dir)
    @test isempty(verify_sha256sums(joinpath(fixtures_dir, "SHA256SUMS")))

    # Generator parity against committed fixtures.
    mktempdir() do tmpdir
        sums = generate_forecast_evaluation_fixtures(tmpdir)
        @test isfile(sums)
        @test isempty(verify_sha256sums(sums))

        committed_files = sort(
            [
                replace(relpath(joinpath(r, f), fixtures_dir), '\\' => '/') for
                    (r, _, fs) in walkdir(fixtures_dir) for f in fs
            ]
        )
        generated_files = sort(
            [
                replace(relpath(joinpath(r, f), tmpdir), '\\' => '/') for
                    (r, _, fs) in walkdir(tmpdir) for f in fs
            ]
        )
        @test committed_files == generated_files
        for rel in committed_files
            @test read(joinpath(tmpdir, rel), String) ==
                read(joinpath(fixtures_dir, rel), String)
        end
    end

    # Property-based held-out self-checks and ScoringRules.jl parity.
    prop = verify_forecast_evaluation_fixtures(fixtures_dir)
    @test prop.ok
    @test isempty(prop.errors)
    @test prop.es_d1_equals_crps
    @test prop.point_mass_crps
    @test prop.vs_shift_invariance
    @test prop.wis_normalisation
    @test prop.baseline_self_ratio
    @test prop.e0_tier1_ok
    @test prop.e1_correlation_ok
    @test prop.e1_scale_reversal_ok
    @test prop.e2_collective_score_ok
    @test prop.e2_unmatched_target_ok
    @test prop.e2_bootstrap_ok
    @test prop.e3_calibration_ok
    @test prop.e3_vintage_reversal_ok
end
