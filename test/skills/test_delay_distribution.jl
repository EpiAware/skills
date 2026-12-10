@testitem "Delay-distribution skill fixtures, parity, and anti-hacking checks" begin
    using EpiAwareSkills: EpiAwareSkills, lint_skills_repo, verify_sha256sums
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "delay-distribution")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    DDF = EpiAwareSkills.DelayDistributionFixtures

    @testset "Deterministic fixture parity and SHA256SUMS" begin
        @test DDF.verify_delay_fixtures(fixtures_dir)
        @test isempty(verify_sha256sums(joinpath(fixtures_dir, "SHA256SUMS")))
    end

    @testset "Skill structure, line budgets, and repository lint" begin
        res = lint_skills_repo(root)
        @test res.ok
        @test isempty(res.errors)
        @test "delay-distribution" in res.checked_skills

        skill_lines = readlines(joinpath(skill_dir, "SKILL.md"))
        @test length(skill_lines) <= 50

        for stage_file in (
                "01-scope-and-audit.md",
                "02-specification-and-scaling.md",
                "03-verify-canonical.md",
                "04-fit-and-diagnose.md",
                "05-report-and-handoff.md",
            )
            p = joinpath(skill_dir, "references", stage_file)
            @test isfile(p)
            @test length(readlines(p)) <= 80
        end
    end

    @testset "AnalyticalSolver vs QuadGKJL parity and Tier 1/2 contracts" begin
        @test DDF.verify_analytical_vs_quadgk() <= 1.0e-10
        contract_errors = DDF.audit_fixture_contracts(fixtures_dir; skill_dir = skill_dir)
        @test isempty(contract_errors)
    end
end
