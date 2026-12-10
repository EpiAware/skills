@testitem "Level 1 token-budget gates and 13-skill trigger-boundary coverage" tags = [:evals] begin
    using EpiAwareSkills: EpiAwareSkills, lint_skills_repo
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)

    @testset "lint_skills_repo enforces L1 budgets and reports bundle footprint" begin
        res = lint_skills_repo(root)
        @test res.ok
        @test isempty(res.errors)
        @test hasproperty(res, :l1_footprint)

        fp = res.l1_footprint
        @test fp.total_chars > 0
        @test fp.total_approx_tokens == cld(fp.total_chars, 4)
        @test Set(keys(fp.per_skill)) == Set(res.checked_skills)

        for (skill, stats) in fp.per_skill
            @test stats.lines <= 50
            @test stats.chars <= 650
            @test stats.approx_tokens == cld(stats.chars, 4)
        end

        # Synthetic negative tests: >50 lines and >650 L1 chars must both fail.
        mktempdir() do dir
            write(joinpath(dir, "plugin.json"), "{}\n")
            mkpath(joinpath(dir, ".agents"))
            write(joinpath(dir, ".agents", "skills.json"), "{}\n")
            mkpath(joinpath(dir, ".claude-plugin"))
            write(
                joinpath(dir, ".claude-plugin", "marketplace.json"),
                """{"plugins":[{"name":"epiaware-skills","strict":false,"skills":["./skills/bloat"]},{"name":"bloat","strict":false,"skills":["./skills/bloat"]}]}""",
            )
            sdir = joinpath(dir, "skills", "bloat")
            mkpath(sdir)
            long_desc = repeat("word ", 140)
            body_lines = join(["Line $i." for i in 1:52], "\n")
            write(
                joinpath(sdir, "SKILL.md"),
                "---\nname: bloat\ndescription: $(strip(long_desc))\nlicense: MIT\n---\n\n$(body_lines)\n",
            )
            bad = lint_skills_repo(dir)
            @test !bad.ok
            @test any(e -> occursin("50 lines", e), bad.errors)
            @test any(e -> occursin("650", e) && occursin("Level 1", e), bad.errors)
        end
    end

    @testset "High-confusion trigger boundaries across all 13 shipped skills" begin
        triggers = EpiAwareSkills.JSON.parse(
            read(joinpath(root, "evals", "triggers.json"), String)
        )
        skills_dir = joinpath(root, "skills")
        shipped_skills = Set(
            d for d in readdir(skills_dir) if
                !startswith(d, ".") && isfile(joinpath(skills_dir, d, "SKILL.md"))
        )
        @test length(shipped_skills) == 13
        @test Set(string.(triggers["target_skills"])) == shipped_skills

        cases = triggers["cases"]
        @test length(cases) == 10 * length(shipped_skills)

        # Verify high-confusion boundaries across original and newly shipped skills.
        neg_pairs = Set(
            (string(c["skill"]), string(c["expected_alternative"]))
                for c in cases if c["should_trigger"] === false
        )
        for (a, b) in (
                ("delay-distribution", "nowcasting"),
                ("nowcasting", "delay-distribution"),
                ("rt-estimation", "forecast-evaluation"),
                ("forecast-evaluation", "rt-estimation"),
                ("epiaware-packages", "epiaware-contributing"),
                ("epiaware-contributing", "epiaware-packages"),
                ("modelling-workflow", "delay-distribution"),
                ("modelling-workflow", "rt-estimation"),
                ("modelling-workflow", "nowcasting"),
                ("modelling-workflow", "forecast-evaluation"),
                ("linelist-data-audit", "delay-distribution"),
                ("linelist-data-audit", "nowcasting"),
                ("linelist-data-audit", "rt-estimation"),
                ("epidemic-forecasting", "forecast-evaluation"),
                ("epidemic-forecasting", "rt-estimation"),
                ("epidemic-forecasting", "nowcasting"),
                ("transmission-pairs", "delay-distribution"),
                ("transmission-pairs", "rt-estimation"),
                ("transmission-pairs", "nowcasting"),
                ("growth-rate-estimation", "rt-estimation"),
                ("growth-rate-estimation", "nowcasting"),
                ("growth-rate-estimation", "transmission-pairs"),
                ("severity-estimation", "delay-distribution"),
                ("severity-estimation", "rt-estimation"),
                ("severity-estimation", "nowcasting"),
            )
            @test (a, b) in neg_pairs
        end

        # Verify julia-workflow has near-miss negative for routine Julia modelling with working env.
        @test any(
            c -> string(c["skill"]) == "julia-workflow" &&
                c["should_trigger"] === false &&
                occursin(r"already working"i, string(c["prompt"])),
            cases,
        )
    end
end
