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
        mkpath(sdir)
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
            See [outside](../../README.md).
            """,
        )
        write(joinpath(dir, "README.md"), "# Root\n")
        prose_bad = lint_skills_repo(dir)
        @test !prose_bad.ok
        @test any(e -> occursin("framework", e), prose_bad.errors)
        @test any(e -> occursin("leverage", e), prose_bad.errors)
        @test any(e -> occursin("US spelling", e), prose_bad.errors)
        @test any(e -> occursin("Multiple sentences on one line", e), prose_bad.errors)
        @test any(e -> occursin("leaves skill directory", e), prose_bad.errors)
    end
end
