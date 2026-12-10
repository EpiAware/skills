@testitem "v0.1 literature fidelity, schema alignment, and signposting polish" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    read_rel(parts...) = read(joinpath(root, "skills", parts...), String)

    @testset "rt-estimation Gostic fidelity and frontmatter hygiene" begin
        rt_skill = read_rel("rt-estimation", "SKILL.md")
        @test occursin(r"^license:\s*MIT$"m, rt_skill)

        gostic = read_rel("rt-estimation", "references", "gostic-best-practices.md")
        @test occursin(r"(\(\\tau - 1\)|\(tau - 1\))\s*/\s*2"i, gostic)
        @test occursin(r"bias.{1,3}variance"i, gostic)
        @test occursin(r"attenuat.*toward\s*`?1`?"i, gostic)

        stage5 = read_rel("rt-estimation", "references", "05-report-and-handoff.md")
        @test occursin(r"five-column table"i, stage5)
        @test !occursin(r"four-column table"i, stage5)

        for stage_file in (
                "02-specification.md",
                "03-verify-canonical.md",
                "04-fit-and-diagnose.md",
            )
            txt = read_rel("rt-estimation", "references", stage_file)
            fm = match(r"\A---\n(.*?)\n---\n"s, txt)
            @test fm !== nothing
            @test !occursin("gostic-best-practices.md", String(fm.captures[1]))
        end
    end

    @testset "forecast-evaluation interval score decomposition" begin
        sg = read_rel("forecast-evaluation", "references", "scoring-guide.md")
        @test occursin("u_k - l_k", sg)
        @test occursin(r"dispersion"i, sg)
        @test occursin(r"underprediction"i, sg)
        @test occursin(r"overprediction"i, sg)
    end

    @testset "delay-distribution Charniga fidelity and cross-skill key alignment" begin
        dd_skill = read_rel("delay-distribution", "SKILL.md")
        @test occursin(r"^license:\s*MIT$"m, dd_skill)

        spec = read_rel("delay-distribution", "references", "02-specification-and-scaling.md")
        @test occursin("ccdf(primary_censored", spec)
        @test !occursin("1 - F_S(obs_cutoff - p_lower)", spec)

        tree = read_rel("delay-distribution", "references", "bias-decision-tree.md")
        @test occursin(r"b\(\\tau\)\s*\\propto\s*f\(\\tau\)\s*e\^\{-r\\tau\}", tree)

        dd_handoff = read_rel("delay-distribution", "references", "downstream-handoff.md")
        rt_handoff = read_rel("rt-estimation", "references", "delay-handoff-contract.md")
        for key in ("gi_source", "truncation_bound_D", "completeness_cdf")
            @test occursin(key, dd_handoff)
            @test occursin(key, rt_handoff)
        end
    end

    @testset "epiaware-contributing and julia-workflow signposting DRY" begin
        contrib_skill = read_rel("epiaware-contributing", "SKILL.md")
        @test occursin("`epiaware-packages`", contrib_skill)
        @test occursin(
            "https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages",
            contrib_skill,
        )
        @test occursin("EpiAwareADTools.jl", contrib_skill)
        @test occursin("EpiAwarePackageTools.jl", contrib_skill)

        mcp_path = joinpath(root, "skills", "julia-workflow", "references", "agent-repl-mcp.md")
        mcp_lines = readlines(mcp_path)
        @test length(mcp_lines) <= 85
        mcp_text = read(mcp_path, String)
        @test occursin("../SKILL.md", mcp_text)
    end
end
