@testitem "Fixture schema versioning, seed rotation, and release workflow" begin
    using EpiAwareSkills: EpiAwareSkills, lint_skills_repo, sha256
    using Test: @test, @test_throws, @testset

    const JSON = EpiAwareSkills.JSON
    root = pkgdir(EpiAwareSkills)

    @testset "FIXTURE_SCHEMA_VERSION constant and committed fixture JSONs" begin
        @test isdefined(EpiAwareSkills, :FIXTURE_SCHEMA_VERSION)
        @test EpiAwareSkills.FIXTURE_SCHEMA_VERSION == "1.0"

        skills_dir = joinpath(root, "skills")
        checked = 0
        for entry in sort(readdir(skills_dir))
            fdir = joinpath(skills_dir, entry, "assets", "fixtures")
            isdir(fdir) || continue
            manifest_path = joinpath(fdir, "data", "manifest.json")
            @test isfile(manifest_path)
            manifest = JSON.parse(read(manifest_path, String))
            @test get(manifest, "fixture_schema_version", nothing) == "1.0"
            checked += 1

            for tier in ("tier1", "tier2")
                tdir = joinpath(fdir, "reference", tier)
                isdir(tdir) || continue
                for fname in sort(readdir(tdir))
                    endswith(fname, ".json") || continue
                    parsed = JSON.parse(read(joinpath(tdir, fname), String))
                    @test get(parsed, "fixture_schema_version", nothing) == "1.0"
                    checked += 1
                end
            end
        end
        @test checked >= 45
    end

    @testset "lint_skills_repo validates fixture_schema_version dynamically" begin
        mktempdir() do dir
            write(joinpath(dir, "plugin.json"), "{}\n")
            mkpath(joinpath(dir, ".agents"))
            write(joinpath(dir, ".agents", "skills.json"), "{}\n")
            mkpath(joinpath(dir, ".claude-plugin"))
            write(
                joinpath(dir, ".claude-plugin", "marketplace.json"),
                """
                {
                  "plugins": [
                    {
                      "name": "demo-skill",
                      "skills": ["./skills/demo-skill"],
                      "strict": false
                    }
                  ]
                }
                """,
            )
            sdir = joinpath(dir, "skills", "demo-skill")
            data_dir = joinpath(sdir, "assets", "fixtures", "data")
            t1_dir = joinpath(sdir, "assets", "fixtures", "reference", "tier1")
            t2_dir = joinpath(sdir, "assets", "fixtures", "reference", "tier2")
            mkpath(data_dir)
            mkpath(t1_dir)
            mkpath(t2_dir)
            write(
                joinpath(sdir, "SKILL.md"),
                """
                ---
                name: demo-skill
                description: Minimal skill for fixture schema version lint tests.
                license: MIT
                ---

                # Demo Skill

                Follow the fixture schema checks.
                """,
            )

            # Missing version across manifest, tier1, and tier2 must fail.
            write(joinpath(data_dir, "manifest.json"), "{\"fixtures\": []}\n")
            write(joinpath(t1_dir, "T1.json"), "{\"id\": \"T1\"}\n")
            write(joinpath(t2_dir, "T2.json"), "{\"fixture_schema_version\": \"9.9\"}\n")

            bad = lint_skills_repo(dir)
            @test !bad.ok
            @test any(
                e -> occursin("manifest.json", e) && occursin("fixture_schema_version", e),
                bad.errors,
            )
            @test any(
                e -> occursin("T1.json", e) && occursin("fixture_schema_version", e),
                bad.errors,
            )
            @test any(
                e -> occursin("T2.json", e) && occursin("fixture_schema_version", e),
                bad.errors,
            )

            # Non-string version must also fail.
            write(joinpath(t2_dir, "T2.json"), "{\"fixture_schema_version\": 1.0}\n")
            bad_type = lint_skills_repo(dir)
            @test any(
                e -> occursin("T2.json", e) && occursin("fixture_schema_version", e),
                bad_type.errors,
            )

            # Valid "1.0" across all three passes cleanly.
            write(
                joinpath(data_dir, "manifest.json"),
                "{\"fixture_schema_version\": \"1.0\", \"fixtures\": []}\n",
            )
            write(
                joinpath(t1_dir, "T1.json"),
                "{\"fixture_schema_version\": \"1.0\", \"id\": \"T1\"}\n",
            )
            write(
                joinpath(t2_dir, "T2.json"),
                "{\"fixture_schema_version\": \"1.0\", \"id\": \"T2\"}\n",
            )
            good = lint_skills_repo(dir)
            @test good.ok
            @test isempty(good.errors)
        end
    end

    @testset "dev/rotate_seeds.jl CLI parser, pin updater, and dry-run rotation" begin
        script_path = joinpath(root, "dev", "rotate_seeds.jl")
        @test isfile(script_path)

        mod = Module()
        Base.include(mod, script_path)
        sr = mod.SeedRotation

        suites = sr.available_fixture_suites()
        suite_names = String[s.skill for s in suites]
        for expected in (
                "delay-distribution",
                "epidemic-forecasting",
                "forecast-evaluation",
                "growth-rate-estimation",
                "linelist-data-audit",
                "nowcasting",
                "rt-estimation",
                "severity-estimation",
                "transmission-pairs",
            )
            @test expected in suite_names
        end

        opts = sr.parse_cli_args(
            ["--salt", "202700", "--skills", "forecast-evaluation", "--dry-run"]
        )
        @test opts.salt == 202700
        @test opts.skills == ["forecast-evaluation"]
        @test opts.dry_run === true

        mktempdir() do dir
            old_hex = repeat("a", 64)
            new_hex = repeat("b", 64)
            skill_md = joinpath(dir, "SKILL.md")
            write(
                skill_md,
                """
                # Demo
                Fixture manifest digest (`SHA256SUMS`): `$old_hex`.
                """,
            )
            @test sr.update_skill_md_pin(skill_md, new_hex) === true
            updated = read(skill_md, String)
            @test occursin(new_hex, updated)
            @test !occursin(old_hex, updated)

            no_pin = joinpath(dir, "NO_PIN.md")
            write(no_pin, "# No pin here\n")
            @test_throws ErrorException sr.update_skill_md_pin(no_pin, new_hex)
        end

        orig_sums = read(
            joinpath(root, "skills", "forecast-evaluation", "assets", "fixtures", "SHA256SUMS"),
            String,
        )
        orig_digest = bytes2hex(sha256(Vector{UInt8}(codeunits(orig_sums))))

        report = sr.rotate_seeds(;
            salt = 101,
            root = root,
            skills = ["forecast-evaluation"],
            dry_run = true,
        )
        @test length(report) == 1
        entry = report[1]
        @test entry.skill == "forecast-evaluation"
        @test entry.dry_run === true
        @test entry.sha256sums_ok === true
        @test entry.schema_ok === true
        @test entry.pin_updated === true
        @test entry.new_digest != orig_digest

        # Dry-run must leave the working tree untouched.
        after_sums = read(
            joinpath(root, "skills", "forecast-evaluation", "assets", "fixtures", "SHA256SUMS"),
            String,
        )
        @test after_sums == orig_sums
    end

    @testset "Release fixtures workflow and seed-rotation docs" begin
        wf_path = joinpath(root, ".github", "workflows", "release-fixtures.yml")
        @test isfile(wf_path)
        wf = read(wf_path, String)
        @test occursin("v*", wf)
        @test occursin("workflow_dispatch", wf)
        @test occursin("SHA256SUMS", wf)
        @test occursin(".tar.gz", wf)
        @test occursin("gh release", wf)

        docs_path = joinpath(root, "docs", "src", "fixtures", "index.md")
        docs = read(docs_path, String)
        @test occursin("fixture_schema_version", docs)
        @test occursin("dev/rotate_seeds.jl", docs)
        @test occursin(r"seed[- ]rotation"i, docs)
        @test occursin(r"release"i, docs)
    end
end
