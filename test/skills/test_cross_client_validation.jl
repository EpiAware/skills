@testitem "Cross-client manifest and skill-isolation validation" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    script_path = joinpath(root, "dev", "validate_cross_client.jl")
    @test isfile(script_path)

    include(script_path)
    using .CrossClientValidate: CrossClientValidate

    @testset "Repository offline cross-client contract" begin
        res = CrossClientValidate.validate_cross_client(
            root; with_cli = false, run_repo_lint = false
        )
        @test res.ok
        @test isempty(res.errors)
        @test length(res.skills) >= 7
        @test res.total_l1_chars > 0
        @test all(
            s -> s.lines <= CrossClientValidate.MAX_ROUTER_LINES &&
                s.l1_chars <= CrossClientValidate.MAX_L1_FRONTMATTER_CHARS,
            res.per_skill,
        )
    end

    function _write_minimal_repo(dir::AbstractString)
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
            ---

            # Alpha

            Single-level router body.
            """,
        )
        mkpath(joinpath(dir, ".claude-plugin"))
        write(
            joinpath(dir, ".claude-plugin", "marketplace.json"),
            """
            {
              "name": "demo-skills",
              "version": "0.1.0",
              "owner": {"name": "Demo"},
              "plugins": [
                {
                  "name": "epiaware-skills",
                  "description": "Bundle",
                  "source": "./",
                  "strict": false,
                  "skills": ["./skills/alpha"]
                },
                {
                  "name": "alpha",
                  "description": "Single skill",
                  "source": "./",
                  "strict": false,
                  "skills": ["./skills/alpha"]
                }
              ]
            }
            """,
        )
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

    @testset "Claude marketplace schema and isolation checks" begin
        mktempdir() do dir
            _write_minimal_repo(dir)
            @test isempty(CrossClientValidate.validate_claude_marketplace(dir))

            mkpath(joinpath(dir, "skills", "beta"))
            write(
                joinpath(dir, "skills", "beta", "SKILL.md"),
                "---\nname: beta\ndescription: Beta skill.\n---\n\n# Beta\n",
            )
            write(joinpath(dir, ".claude-plugin", "plugin.json"), "{}\n")
            write(
                joinpath(dir, ".claude-plugin", "marketplace.json"),
                """
                {
                  "name": "demo-skills",
                  "owner": {"name": "Demo"},
                  "plugins": [
                    {
                      "name": "alpha",
                      "description": "Leaks beta",
                      "source": "./",
                      "strict": true,
                      "skills": ["./skills/alpha", "./skills/beta"]
                    },
                    {
                      "name": "alpha",
                      "description": "Duplicate name",
                      "source": "./",
                      "strict": false,
                      "skills": ["./skills/alpha"]
                    }
                  ]
                }
                """,
            )
            errs = CrossClientValidate.validate_claude_marketplace(dir)
            @test any(e -> occursin(".claude-plugin/plugin.json", e), errs)
            @test any(e -> occursin("Duplicate plugin", e), errs)
            @test any(e -> occursin("strict = false", e), errs)
            @test any(e -> occursin("must declare skills = [\"./skills/alpha\"]", e), errs)
            @test any(e -> occursin("Missing per-skill plugin 'beta'", e), errs)
        end
    end

    @testset "agentskills.io discovery and L1 budget checks" begin
        mktempdir() do dir
            _write_minimal_repo(dir)
            ok_res = CrossClientValidate.validate_agentskills_structure(dir)
            @test ok_res.ok

            mkpath(joinpath(dir, "skills", "alpha", "nested"))
            write(joinpath(dir, "skills", "alpha", "nested", "SKILL.md"), "# Nested\n")
            long_desc = repeat("word ", 140)
            extra_lines = repeat("Line.\n", 55)
            write(
                joinpath(dir, "skills", "alpha", "SKILL.md"),
                "---\nname: alpha\ndescription: $long_desc\n---\n\n$extra_lines",
            )
            bad_res = CrossClientValidate.validate_agentskills_structure(dir)
            @test !bad_res.ok
            @test any(e -> occursin("Nested SKILL.md", e), bad_res.errors)
            @test any(e -> occursin("L1 frontmatter", e), bad_res.errors)
            @test any(e -> occursin("exceeds $(CrossClientValidate.MAX_ROUTER_LINES) lines", e), bad_res.errors)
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
