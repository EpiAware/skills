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
        @test any(e -> occursin("US spelling", e), prose_bad.errors)
        @test any(e -> occursin("Multiple sentences on one line", e), prose_bad.errors)
        @test any(e -> occursin("leaves skill directory", e), prose_bad.errors)
    end
end

@testitem "EpiAwarePackageTools prose checks across skills, templates, docs, and READMEs" begin
    using EpiAwarePackageTools: EpiAwarePackageTools
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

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

    @testset "docs/src/**/*.md" begin
        docs_src = joinpath(root, "docs", "src")
        generated = Set(["index.md", "release-notes.md"])
        checked = 0
        for (dir, dirs, files) in walkdir(docs_src)
            filter!(d -> d != "lib" && d != ".vitepress", dirs)
            for f in sort(files)
                endswith(f, ".md") || continue
                rel = replace(relpath(joinpath(dir, f), docs_src), '\\' => '/')
                rel in generated && continue
                checked += 1
                EpiAwarePackageTools.test_readme_prose(joinpath(dir, f))
            end
        end
        @test checked > 0
    end

    for extra_rel in (joinpath("evals", "README.md"), joinpath("dev", "cross_language", "README.md"))
        p = joinpath(root, extra_rel)
        @testset "$extra_rel" begin
            @test isfile(p)
            EpiAwarePackageTools.test_readme_prose(p)
        end
    end
end

@testitem "Standardised fixture generator submodule entry points" begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    for (submod, fn) in (
            (:LinelistDataAuditFixtures, :generate_linelist_data_audit_fixtures),
            (:GrowthRateEstimationFixtures, :generate_growth_rate_fixtures),
            (:DelayDistributionFixtures, :generate_delay_fixtures),
            (:RtEstimationFixtures, :generate_rt_fixtures),
            (:NowcastingFixtures, :generate_nowcasting_fixtures),
            (:ForecastEvaluationFixtures, :generate_forecast_evaluation_fixtures),
            (:EpidemicForecastingFixtures, :generate_epidemic_forecasting_fixtures),
            (:TransmissionPairsFixtures, :generate_transmission_pairs_fixtures),
            (:SeverityEstimationFixtures, :generate_severity_estimation_fixtures),
        )
        @test isdefined(EpiAwareSkills, submod)
        m = getfield(EpiAwareSkills, submod)
        @test m isa Module
        @test isdefined(m, fn)
        @test getfield(m, fn) isa Function
    end

    @test !isdefined(EpiAwareSkills, :_NowcastingFixtures)
    @test !isdefined(EpiAwareSkills, :generate_forecast_evaluation_fixtures)

    root = pkgdir(EpiAwareSkills)
    root_project = read(joinpath(root, "Project.toml"), String)
    @test !occursin("Integrals =", root_project)
    cal_project = read(joinpath(root, "dev", "calibration", "Project.toml"), String)
    @test occursin("CensoredDistributions =", cal_project)
    @test !occursin("FastGaussQuadrature =", cal_project)
end

@testitem "Manifest version sync with Project.toml" begin
    using EpiAwareSkills: lint_skills_repo
    using Test: @test

    function _write_versioned_repo(
            dir::AbstractString;
            project_toml::AbstractString = "name = \"Demo\"\nversion = \"0.2.0\"\n",
            plugin_json::AbstractString = "{\"name\":\"demo\",\"version\":\"0.2.0\"}\n",
            marketplace_json::AbstractString = """
            {
              "name": "demo",
              "version": "0.2.0",
              "plugins": [
                {"name": "demo", "version": "0.2.0", "strict": false, "skills": []}
              ]
            }
            """,
        )
        write(joinpath(dir, "Project.toml"), project_toml)
        write(joinpath(dir, "plugin.json"), plugin_json)
        mkpath(joinpath(dir, ".agents"))
        write(joinpath(dir, ".agents", "skills.json"), "{\"entries\":[]}\n")
        mkpath(joinpath(dir, ".claude-plugin"))
        write(joinpath(dir, ".claude-plugin", "marketplace.json"), marketplace_json)
        return nothing
    end

    # Aligned versions pass (including trailing TOML comment).
    mktempdir() do dir
        _write_versioned_repo(
            dir;
            project_toml = "name = \"Demo\"\nversion = \"0.2.0\" # release\n",
        )
        res = lint_skills_repo(dir)
        @test res.ok
        @test isempty(res.errors)
    end

    # Optional per-entry version omitted in marketplace.json passes when top-level aligns.
    mktempdir() do dir
        _write_versioned_repo(
            dir;
            marketplace_json = """
            {
              "name": "demo",
              "version": "0.2.0",
              "plugins": [
                {"name": "demo", "strict": false, "skills": []}
              ]
            }
            """,
        )
        res = lint_skills_repo(dir)
        @test res.ok
        @test isempty(res.errors)
    end

    # Drifted plugin.json version fails.
    mktempdir() do dir
        _write_versioned_repo(
            dir;
            plugin_json = "{\"name\":\"demo\",\"version\":\"0.1.0\"}\n",
        )
        res = lint_skills_repo(dir)
        @test !res.ok
        @test any(
            e -> occursin("plugin.json", e) && occursin("0.2.0", e),
            res.errors,
        )
    end

    # Drifted marketplace top-level and per-entry versions fail.
    mktempdir() do dir
        _write_versioned_repo(
            dir;
            marketplace_json = """
            {
              "name": "demo",
              "version": "0.1.0",
              "plugins": [
                {"name": "demo", "version": "0.1.0", "strict": false, "skills": []}
              ]
            }
            """,
        )
        res = lint_skills_repo(dir)
        @test !res.ok
        @test any(
            e -> occursin("Version mismatch in .claude-plugin/marketplace.json:", e),
            res.errors,
        )
        @test any(
            e -> occursin(".claude-plugin/marketplace.json plugin 'demo'", e),
            res.errors,
        )
    end

    # Missing versions in plugin.json and marketplace top-level fail.
    mktempdir() do dir
        _write_versioned_repo(
            dir;
            plugin_json = "{\"name\":\"demo\"}\n",
            marketplace_json = "{\"name\":\"demo\",\"plugins\":[]}\n",
        )
        res = lint_skills_repo(dir)
        @test !res.ok
        @test any(e -> occursin("Missing version in plugin.json", e), res.errors)
        @test any(
            e -> occursin("Missing top-level version in .claude-plugin/marketplace.json", e),
            res.errors,
        )
    end

    # Missing top-level version in Project.toml fails (subsection keys ignored).
    mktempdir() do dir
        _write_versioned_repo(
            dir;
            project_toml = "name = \"Demo\"\n\n[compat]\nversion = \"0.2.0\"\n",
        )
        res = lint_skills_repo(dir)
        @test !res.ok
        @test any(e -> occursin("Missing top-level version in Project.toml", e), res.errors)
    end
end

@testitem "Consolidated skill-structure invariants and shared JSON writer" begin
    using EpiAwareSkills: EpiAwareSkills, lint_skills_repo
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)

    @testset "Portable frontmatter allowlist and one-level-deep reference links" begin
        mktempdir() do dir
            write(joinpath(dir, "plugin.json"), "{\"name\":\"demo\",\"version\":\"0.1.0\"}\n")
            mkpath(joinpath(dir, ".agents"))
            write(joinpath(dir, ".agents", "skills.json"), "{\"entries\":[]}\n")
            mkpath(joinpath(dir, ".claude-plugin"))
            write(
                joinpath(dir, ".claude-plugin", "marketplace.json"),
                "{\"name\":\"demo\",\"plugins\":[]}\n",
            )
            sdir = joinpath(dir, "skills", "demo")
            mkpath(joinpath(sdir, "references", "sub"))
            write(joinpath(sdir, "references", "guide.md"), "# Guide\n\nShort guide.\n")
            write(joinpath(sdir, "references", "orphan.md"), "# Orphan\n\nUnlinked file.\n")
            write(joinpath(sdir, "references", "sub", "deep.md"), "# Deep\n\nNested ref.\n")
            write(
                joinpath(sdir, "SKILL.md"),
                """
                ---
                name: demo
                description: Demo skill for consolidated lint assertions.
                custom-key: not-portable
                ---

                # Demo

                See [guide](references\\guide.md).
                """,
            )

            res = lint_skills_repo(dir)
            @test !res.ok
            @test any(e -> occursin("custom-key", e), res.errors)
            @test any(e -> occursin("orphan.md", e), res.errors)
            @test any(e -> occursin("deep.md", e), res.errors)
            @test any(e -> occursin("POSIX", e) || occursin("backslash", e), res.errors)
        end
    end

    @testset "Shared deterministic sorted-key JSON writer" begin
        @test isdefined(EpiAwareSkills, :_save_json)
        mktempdir() do dir
            p1 = joinpath(dir, "a.json")
            p2 = joinpath(dir, "b.json")
            d1 = Dict("z" => 1, "a" => [1, 2, 3], "m" => (b = true, c = nothing))
            d2 = Dict("m" => (b = true, c = nothing), "z" => 1, "a" => [1, 2, 3])
            EpiAwareSkills._save_json(p1, d1)
            EpiAwareSkills._save_json(p2, d2)
            @test read(p1, String) == read(p2, String)
            parsed = EpiAwareSkills.JSON.parse(read(p1, String))
            @test parsed["z"] == 1
            @test parsed["a"] == [1, 2, 3]
            @test parsed["m"]["b"] === true
            @test parsed["m"]["c"] === nothing
        end
    end
end

@testitem "No bare DIC acronym in user-facing skill and docs prose" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    skills_dir = joinpath(root, "skills")
    checked = Ref(0)
    for skill in sort(readdir(skills_dir))
        sdir = joinpath(skills_dir, skill)
        isdir(sdir) || continue
        files = String[joinpath(sdir, "SKILL.md")]
        rdir = joinpath(sdir, "references")
        if isdir(rdir)
            for fname in sort(readdir(rdir))
                endswith(fname, ".md") && push!(files, joinpath(rdir, fname))
            end
        end
        for fpath in files
            isfile(fpath) || continue
            checked[] += 1
            txt = read(fpath, String)
            @test !occursin(r"\bDIC\b", txt)
        end
    end

    generated_docs = Set(
        ["index.md", "release-notes.md", "lib/public.md", "lib/internals.md"],
    )
    docs_src = joinpath(root, "docs", "src")
    for (dir, _, files) in walkdir(docs_src)
        for fname in sort(files)
            endswith(fname, ".md") || continue
            fpath = joinpath(dir, fname)
            rel = replace(relpath(fpath, docs_src), '\\' => '/')
            rel in generated_docs && continue
            checked[] += 1
            @test !occursin(r"\bDIC\b", read(fpath, String))
        end
    end
    @test checked[] > 0
end

@testitem "README lists every shipped skill" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    installed = sort!(
        String[
            d for d in readdir(joinpath(root, "skills")) if
                !startswith(d, ".") && isdir(joinpath(root, "skills", d))
        ],
    )
    @test !isempty(installed)

    readme = read(joinpath(root, "README.md"), String)
    for skill in installed
        @test occursin(skill, readme)
    end
end

@testitem "Docs Diataxis layout and single-catalogue skills docs" tags = [:skills] begin
    using EpiAwarePackageTools: EpiAwarePackageTools
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)

    @testset "EpiAwarePackageTools docs layout" begin
        EpiAwarePackageTools.test_docs_layout(root)
    end

    @testset "Single skills catalogue links every shipped SKILL.md" begin
        skills_docs_dir = joinpath(root, "docs", "src", "skills")
        @test sort(readdir(skills_docs_dir)) == ["index.md"]

        installed = sort!(
            String[
                d for d in readdir(joinpath(root, "skills")) if
                    !startswith(d, ".") && isdir(joinpath(root, "skills", d))
            ],
        )
        catalogue = read(joinpath(skills_docs_dir, "index.md"), String)
        for skill in installed
            @test occursin("skills/$skill/SKILL.md", catalogue)
        end
    end

    @testset "Fixture docs live under standard Diataxis directories" begin
        @test !isdir(joinpath(root, "docs", "src", "fixtures"))
        @test isfile(
            joinpath(root, "docs", "src", "explanation", "verification-architecture.md")
        )
        @test isfile(joinpath(root, "docs", "src", "reference", "fixture-catalogue.md"))
    end
end
