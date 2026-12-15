@testitem "modular per-skill installation manifests and docs" tags = [:lint] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    installed_skills = Set(
        d for d in readdir(joinpath(root, "skills")) if
            !startswith(d, ".") && isdir(joinpath(root, "skills", d))
    )

    expected_skills = Set(
        [
            "linelist-data-audit",
            "modelling-workflow",
            "growth-rate-estimation",
            "delay-distribution",
            "rt-estimation",
            "nowcasting",
            "epidemic-forecasting",
            "forecast-evaluation",
            "severity-estimation",
            "epiaware-packages",
            "julia-workflow",
            "epiaware-contributing",
            "transmission-pairs",
        ]
    )
    @test expected_skills ⊆ installed_skills

    # Root .claude-plugin/plugin.json must stay absent so strict:false entries
    # load.
    @test !isfile(joinpath(root, ".claude-plugin", "plugin.json"))

    mp = EpiAwareSkills.JSON.parse(
        read(joinpath(root, ".claude-plugin", "marketplace.json"), String)
    )
    plugins = Dict(string(p["name"]) => p for p in mp["plugins"])

    @test haskey(plugins, "epiaware-skills")
    bundle = plugins["epiaware-skills"]
    @test bundle["strict"] === false
    @test bundle["source"] == "./"
    @test haskey(bundle, "version")
    @test haskey(bundle, "author")
    @test Set(string.(bundle["skills"])) == Set(
        "./skills/" .* collect(installed_skills)
    )

    for skill in expected_skills
        @test haskey(plugins, skill)
        entry = plugins[skill]
        @test entry["strict"] === false
        @test entry["source"] == "./"
        @test collect(string.(entry["skills"])) == ["./skills/$skill"]
        @test haskey(entry, "version")
        @test haskey(entry, "author")
    end

    # Antigravity root plugin.json carries version and existing logo path.
    agy_manifest = EpiAwareSkills.JSON.parse(
        read(joinpath(root, "plugin.json"), String)
    )
    @test haskey(agy_manifest, "version")
    @test isfile(joinpath(root, string(agy_manifest["logo"])))

    # Workspace auto-discovery points at canonical skills/ tree.
    agy_skills = EpiAwareSkills.JSON.parse(
        read(joinpath(root, ".agents", "skills.json"), String)
    )
    @test agy_skills["entries"][1]["path"] == "skills"

    # README documents pick-and-choose installation across all three clients.
    readme = read(joinpath(root, "README.md"), String)
    @test occursin(
        "claude plugin install delay-distribution@epiaware-skills",
        readme
    )
    @test occursin(
        "npx skills add EpiAware/skills --skill delay-distribution",
        readme
    )
    @test occursin("include_only", readme)
end
