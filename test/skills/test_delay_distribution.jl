@testitem "Delay-distribution skill fixtures, parity, and anti-hacking checks" setup = [JsonParity] begin
    using EpiAwareSkills: EpiAwareSkills, verify_sha256sums
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "delay-distribution")
    fixtures_dir = joinpath(skill_dir, "assets", "fixtures")
    DDF = EpiAwareSkills.DelayDistributionFixtures

    @testset "Deterministic fixture parity and SHA256SUMS" begin
        mktempdir() do tmp
            gen_files = DDF.generate(tmp)
            @test endswith(last(gen_files), "SHA256SUMS")
            for p_gen in gen_files
                rel = relpath(p_gen, tmp)
                rel == "SHA256SUMS" && continue
                p_ref = joinpath(fixtures_dir, rel)
                @test isfile(p_ref)
                if endswith(rel, ".json")
                    a = EpiAwareSkills.JSON.parse(read(p_gen, String))
                    b = EpiAwareSkills.JSON.parse(read(p_ref, String))
                    @test _json_approx_equal(a, b; rtol = 1.0e-5, atol = 1.0e-6)
                else
                    @test read(p_gen, String) == read(p_ref, String)
                end
            end
        end
        @test isempty(verify_sha256sums(joinpath(fixtures_dir, "SHA256SUMS")))
    end

    @testset "Skill structure and line budgets" begin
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

    @testset "Tier 1/2 contracts and EpiAware package delegation" begin
        @test !isdefined(DDF, :verify_analytical_vs_quadgk)
        contract_errors = DDF.audit_fixture_contracts(fixtures_dir; skill_dir = skill_dir)
        @test isempty(contract_errors)
    end
end
