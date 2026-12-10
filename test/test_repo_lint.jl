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
    end
end
