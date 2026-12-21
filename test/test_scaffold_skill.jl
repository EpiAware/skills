@testitem "Skill scaffolding and mechanical manifest regeneration" tags = [:lint] setup = [SkillTestHelpers] begin
    using EpiAwarePackageTools: EpiAwarePackageTools
    using EpiAwareSkills: EpiAwareSkills, lint_skills_repo, scaffold_skill,
        sync_skill_manifests
    using Test: @test, @test_throws, @testset

    root = pkgdir(EpiAwareSkills)

    @testset "Repository marketplace.json is in canonical sync" begin
        chk = sync_skill_manifests(root; check = true)
        @test chk.ok
        @test !chk.changed
        @test length(chk.skills) >= 7
        @test issorted(chk.skills)
    end

    @testset "scaffold_skill validates arguments" begin
        mktempdir() do dir
            @test_throws ArgumentError scaffold_skill("Bad_Name"; root = dir)
            @test_throws ArgumentError scaffold_skill("../escape"; root = dir)
            EpiAwarePackageTools.test_option_validation(
                k -> scaffold_skill("valid-name"; kind = k, root = dir),
                (:domain, :tooling),
            )
        end
    end

    @testset "scaffold_skill creates lint-clean domain skill and syncs manifest" begin
        mktempdir() do dir
            SkillTestHelpers.make_minimal_repo(dir; version = "0.2.0")
            rm(joinpath(dir, ".claude-plugin", "marketplace.json"))
            # Copy template directory into isolated sandbox.
            cp(
                joinpath(root, "templates"),
                joinpath(dir, "templates"),
            )

            sc = scaffold_skill("serology-analysis"; root = dir)
            @test sc.skill == "serology-analysis"
            @test sc.kind == :domain
            @test isfile(
                joinpath(dir, "skills", "serology-analysis", "SKILL.md")
            )
            @test isfile(
                joinpath(
                    dir,
                    "skills",
                    "serology-analysis",
                    "references",
                    "01-scope-and-audit.md"
                ),
            )
            @test isfile(
                joinpath(
                    dir,
                    "skills",
                    "serology-analysis",
                    "references",
                    "05-report-and-handoff.md",
                ),
            )
            @test isfile(
                joinpath(
                    dir,
                    "skills",
                    "serology-analysis",
                    "references",
                    "serology-analysis-checklist.md",
                ),
            )
            @test isfile(
                joinpath(dir, "test", "skills", "test_serology_analysis.jl")
            )
            @test !isfile(
                joinpath(dir, "docs", "src", "skills", "serology-analysis.md")
            )

            # Refuses overwrite without force = true.
            @test_throws ArgumentError scaffold_skill(
                "serology-analysis";
                root = dir
            )

            # Mechanical manifest sync generates deterministic marketplace.json.
            res1 = sync_skill_manifests(dir)
            @test res1.ok
            @test res1.changed
            @test res1.skills == ["serology-analysis"]

            # Second sync is a deterministic no-op.
            res2 = sync_skill_manifests(dir)
            @test res2.ok
            @test !res2.changed

            # Scaffolded skill + synced manifest pass lint_skills_repo cleanly.
            lint_res = lint_skills_repo(dir)
            @test lint_res.ok
            @test isempty(lint_res.errors)

            # Adding a second skill makes marketplace stale until re-synced.
            scaffold_skill("alpha-helper"; kind = :tooling, root = dir)
            @test !sync_skill_manifests(dir; check = true).ok
            stale_lint = lint_skills_repo(dir)
            @test !stale_lint.ok
            @test any(
                e -> occursin("sync_skill_manifests", e),
                stale_lint.errors
            )

            # Re-syncing sorts skills deterministically and restores green lint.
            res3 = sync_skill_manifests(dir)
            @test res3.ok
            @test res3.changed
            @test res3.skills == ["alpha-helper", "serology-analysis"]
            mp = EpiAwareSkills.JSON.parse(
                read(
                    joinpath(dir, ".claude-plugin", "marketplace.json"),
                    String
                ),
            )
            @test mp["version"] == "0.2.0"
            @test [string(p["name"]) for p in mp["plugins"]] ==
                ["epiaware-skills", "alpha-helper", "serology-analysis"]
            @test mp["plugins"][1]["skills"] ==
                ["./skills/alpha-helper", "./skills/serology-analysis"]
            @test lint_skills_repo(dir).ok
        end
    end
end
