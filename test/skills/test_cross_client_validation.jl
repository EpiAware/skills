@testitem "Cross-client manifest and skill-isolation validation" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    script_path = joinpath(root, "dev", "validate_cross_client.jl")
    @test isfile(script_path)

    include(script_path)
    using .CrossClientValidate: CrossClientValidate

    @testset "Repository offline Antigravity and manifest sync contract" begin
        @test isempty(CrossClientValidate.validate_antigravity_manifests(root))
        res = CrossClientValidate.validate_cross_client(
            root; with_cli = false, run_repo_lint = false
        )
        @test res.ok
        @test isempty(res.errors)
        @test length(res.skills) >= 7
    end

    function _write_minimal_repo(dir::AbstractString)
        write(joinpath(dir, "Project.toml"), "name = \"Demo\"\nversion = \"0.1.0\"\n")
        mkpath(joinpath(dir, "docs", "src", "assets"))
        write(joinpath(dir, "docs", "src", "assets", "logo.svg"), "<svg/>\n")
        write(
            joinpath(dir, "plugin.json"),
            """
            {
              "name": "demo-skills",
              "version": "0.1.0",
              "logo": "docs/src/assets/logo.svg",
              "author": {"name": "Demo"},
              "repository": "https://example.org/demo"
            }
            """,
        )
        mkpath(joinpath(dir, ".agents"))
        write(
            joinpath(dir, ".agents", "skills.json"),
            "{\"entries\":[{\"path\":\"skills\"}]}\n",
        )
        mkpath(joinpath(dir, "skills", "alpha"))
        write(
            joinpath(dir, "skills", "alpha", "SKILL.md"),
            """
            ---
            name: alpha
            description: Concise test skill for cross-client validation.
            license: MIT
            ---

            # Alpha

            Single-level router body.
            """,
        )
        EpiAwareSkills.sync_skill_manifests(dir)
        return nothing
    end

    @testset "Antigravity manifest checks" begin
        mktempdir() do dir
            _write_minimal_repo(dir)
            @test isempty(CrossClientValidate.validate_antigravity_manifests(dir))

            rm(joinpath(dir, "docs", "src", "assets", "logo.svg"))
            write(joinpath(dir, "mcp_config.json"), "{}\n")
            write(
                joinpath(dir, ".agents", "skills.json"),
                "{\"entries\":[{\"path\":\"missing-dir\"}]}\n",
            )
            errs = CrossClientValidate.validate_antigravity_manifests(dir)
            @test any(e -> occursin("logo", e), errs)
            @test any(e -> occursin("mcp_config.json", e), errs)
            @test any(e -> occursin("missing-dir", e), errs)
        end
    end

    @testset "Delegated lint_skills_repo and sync_skill_manifests checks" begin
        mktempdir() do dir
            _write_minimal_repo(dir)
            ok_res = CrossClientValidate.validate_cross_client(
                dir; with_cli = false, run_repo_lint = true
            )
            @test ok_res.ok
            @test ok_res.skills == ["alpha"]
            @test ok_res.total_l1_chars > 0
            @test length(ok_res.per_skill) == 1

            # Mutate marketplace and exceed router/L1 limits to verify delegation.
            mkpath(joinpath(dir, "skills", "alpha", "nested"))
            write(joinpath(dir, "skills", "alpha", "nested", "SKILL.md"), "# Nested\n")
            long_desc = repeat("word ", 140)
            extra_lines = repeat("Line.\n", 55)
            write(
                joinpath(dir, "skills", "alpha", "SKILL.md"),
                "---\nname: alpha\ndescription: $long_desc\n---\n\n$extra_lines",
            )
            write(joinpath(dir, ".claude-plugin", "plugin.json"), "{}\n")
            write(joinpath(dir, ".claude-plugin", "marketplace.json"), "{}\n")
            bad_res = CrossClientValidate.validate_cross_client(
                dir; with_cli = false, run_repo_lint = true
            )
            @test !bad_res.ok
            @test any(e -> occursin(".claude-plugin/plugin.json", e), bad_res.errors)
            @test any(e -> occursin("Nested SKILL.md", e), bad_res.errors)
            @test any(e -> occursin("Level 1 frontmatter", e), bad_res.errors)
            @test any(
                e -> occursin("exceeds $(CrossClientValidate.MAX_ROUTER_LINES) lines", e),
                bad_res.errors,
            )
            @test any(e -> occursin("marketplace.json", e), bad_res.errors)
        end
    end

    @testset "Offline mocked CLI validation and isolation smoke test" begin
        mktempdir() do dir
            _write_minimal_repo(dir)

            ok_runner = (cmd, cwd) -> begin
                args = cmd.exec
                if "--list" in args
                    return (ok = true, output = "\e[36malpha\e[0m\n")
                elseif "--skill" in args
                    idx = findfirst(==("--skill"), args)
                    skill = args[idx + 1]
                    mkpath(joinpath(cwd, ".claude", "skills", skill))
                    write(joinpath(cwd, ".claude", "skills", skill, "SKILL.md"), "# ok\n")
                    return (ok = true, output = "Installed 1 skill")
                else
                    return (ok = true, output = "{\"success\":true}")
                end
            end
            @test isempty(
                CrossClientValidate.validate_cli_tools(
                    dir, ["alpha"];
                    runner = ok_runner,
                    claude_bin = "/usr/bin/claude",
                    skills_bin = "/usr/bin/skills",
                ),
            )

            leak_runner = (cmd, cwd) -> begin
                args = cmd.exec
                if "validate" in args
                    return (ok = false, output = "strict validation error")
                elseif "--list" in args
                    return (ok = true, output = "other-skill\n")
                elseif "--skill" in args
                    for s in ("alpha", "leaked-sibling")
                        mkpath(joinpath(cwd, ".claude", "skills", s))
                        write(joinpath(cwd, ".claude", "skills", s, "SKILL.md"), "# x\n")
                    end
                    return (ok = true, output = "Installed 2 skills")
                end
                return (ok = false, output = "unexpected")
            end
            errs = CrossClientValidate.validate_cli_tools(
                dir, ["alpha"];
                runner = leak_runner,
                claude_bin = "/usr/bin/claude",
                skills_bin = "/usr/bin/skills",
            )
            @test any(e -> occursin("claude plugin validate", e), errs)
            @test any(e -> occursin("missing 'alpha'", e), errs)
            @test any(e -> occursin("leaked-sibling", e), errs)
        end
    end

    @testset "GitHub Actions workflow hygiene" begin
        wf = joinpath(root, ".github", "workflows", "skills-validate.yaml")
        @test isfile(wf)
        txt = read(wf, String)
        @test occursin("dev/validate_cross_client.jl", txt)
        @test occursin("skills/**", txt)
        @test occursin("plugin.json", txt)
        @test occursin(".agents/**", txt)
        @test occursin(".claude-plugin/**", txt)
        @test !occursin(".py", txt)
    end
end
