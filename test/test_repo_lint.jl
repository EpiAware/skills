@testitem "Skills repository lint and SHA256 helpers" begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    res = lint_skills_repo(root)
    @test res.ok
    @test isempty(res.errors)

    mktempdir() do dir
        data_dir = joinpath(dir, "data")
        mkpath(data_dir)
        write(joinpath(data_dir, "sample.csv"), "id,x\n1,2.0\n")
        sums = write_sha256sums(dir)
        @test isfile(sums)
        @test isempty(verify_sha256sums(sums))

        write(joinpath(data_dir, "sample.csv"), "id,x\n1,9.0\n")
        errs = verify_sha256sums(sums)
        @test length(errs) == 1
        @test occursin("SHA-256 mismatch", errs[1])
    end

    mktempdir() do dir
        write(joinpath(dir, "plugin.json"), "{}\n")
        mkpath(joinpath(dir, ".agents"))
        write(joinpath(dir, ".agents", "skills.json"), "{}\n")
        mkpath(joinpath(dir, ".claude-plugin"))
        write(joinpath(dir, ".claude-plugin", "plugin.json"), "{}\n")
        write(joinpath(dir, ".claude-plugin", "marketplace.json"), "{}\n")
        write(joinpath(dir, "mcp_config.json"), "{}\n")
        bad = lint_skills_repo(dir)
        @test !bad.ok
        @test any(e -> occursin("mcp_config.json", e), bad.errors)

        rm(joinpath(dir, "mcp_config.json"))
        sdir = joinpath(dir, "skills", "demo")
        mkpath(joinpath(sdir, "references"))
        write(joinpath(sdir, "references", "guide.md"), "# Guide\n")
        write(
            joinpath(sdir, "SKILL.md"),
            """
            ---
            name: demo
            description: Demo skill for prose and link linting.
            license: MIT
            ---

            # Demo

            This sentence leverages a framework and visualizes behavior. Second sentence on the same line.
            See [guide](references/guide.md) and [outside](../../README.md).
            """,
        )
        write(joinpath(dir, "README.md"), "# Root\n")
        prose_bad = lint_skills_repo(dir)
        @test !prose_bad.ok
        @test !any(e -> occursin("guide.md", e), prose_bad.errors)
        @test any(e -> occursin("framework", e), prose_bad.errors)
        @test any(e -> occursin("leverage", e), prose_bad.errors)
        @test any(e -> occursin("US spelling", e), prose_bad.errors)
        @test any(e -> occursin("Multiple sentences on one line", e), prose_bad.errors)
        @test any(e -> occursin("leaves skill directory", e), prose_bad.errors)
    end
end

@testitem "EpiAwarePackageTools prose checks across skills and templates" begin
    using EpiAwarePackageTools: EpiAwarePackageTools
    using EpiAwareSkills: EpiAwareSkills
    using Test: @testset

    root = pkgdir(EpiAwareSkills)
    for sub in ("skills", "templates")
        base = joinpath(root, sub)
        isdir(base) || continue
        for (dir, _, files) in walkdir(base)
            for f in sort(files)
                endswith(f, ".md") || continue
                p = joinpath(dir, f)
                rel = relpath(p, root)
                txt = read(p, String)
                body = startswith(txt, "---\n") ?
                    replace(txt, r"^---\n.*?\n---\n"s => "") : txt
                @testset "$rel" begin
                    mktemp() do tp, io
                        write(io, body)
                        close(io)
                        EpiAwarePackageTools.test_readme_prose(tp)
                    end
                end
            end
        end
    end
end

@testitem "Standardised fixture generator submodule entry points" begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    for (submod, fn) in (
            (:DelayDistributionFixtures, :generate_delay_fixtures),
            (:RtEstimationFixtures, :generate_rt_fixtures),
            (:NowcastingFixtures, :generate_nowcasting_fixtures),
            (:ForecastEvaluationFixtures, :generate_forecast_evaluation_fixtures),
            (:EpidemicForecastingFixtures, :generate_epidemic_forecasting_fixtures),
        )
        @test isdefined(EpiAwareSkills, submod)
        m = getfield(EpiAwareSkills, submod)
        @test m isa Module
        @test isdefined(m, fn)
        @test getfield(m, fn) isa Function
    end

    @test !isdefined(EpiAwareSkills, :_NowcastingFixtures)
    @test !isdefined(EpiAwareSkills, :generate_forecast_evaluation_fixtures)
end
