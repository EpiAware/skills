@testitem "Delay-distribution skill fixtures, parity, and anti-hacking checks" tags = [:fixtures] setup = [SkillTestHelpers] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "delay-distribution")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    DDF = EpiAwareSkills.DelayDistributionFixtures

    @testset "Deterministic fixture parity and SHA256SUMS" begin
        # FiniteDiff SE/CI-width summaries vary up to ~2.22e-3 across
        # Julia 1.12/1.13.
        SkillTestHelpers.assert_fixture_parity(DDF, fixtures_dir; rtol = 5.0e-3)
    end

    @testset "Stage line budgets" begin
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

    @testset "Tier 1/2 contracts and EpiAware package delegation" begin
        @test !isdefined(DDF, :verify_analytical_vs_quadgk)
        contract_errors = DDF.audit_fixture_contracts(
            fixtures_dir;
            skill_dir = skill_dir,
        )
        @test isempty(contract_errors)
    end
end
