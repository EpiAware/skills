@testitem "render_skill_docs frontmatter, links, EditURL, and cleanup" tags = [:lint] begin
    using EpiAwareSkills: EpiAwareSkills, render_skill_docs
    using Test: @test, @testset

    mktempdir() do tmp
        # Keep a tracked overview index and a stale skill folder to verify
        # cleanup.
        out_dir = joinpath(tmp, "docs", "src", "skills")
        mkpath(joinpath(out_dir, "stale-skill"))
        write(joinpath(out_dir, "index.md"), "# Skills Catalogue\n")
        write(joinpath(out_dir, "stale-skill", "index.md"), "# Stale\n")

        # Create a minimal fixture-bearing skill with tricky link and backtick
        # cases.
        sdir = joinpath(tmp, "skills", "demo-skill")
        mkpath(joinpath(sdir, "references"))
        mkpath(joinpath(sdir, "assets", "fixtures", "data"))
        write(joinpath(sdir, "assets", "fixtures", "README.md"), "# Fixtures\n")

        write(
            joinpath(sdir, "SKILL.md"),
            """
            ---
            name: demo-skill
            description: Demo skill for testing rendered documentation pages.
            license: MIT
            ---

            # Demo Skill

            Read [stage one](references/01-stage.md) and [anchor](references/01-stage.md#step-2).
            Read [fixtures readme](assets/fixtures/README.md) and [data dir](assets/fixtures/data).
            Keep inline `[lit](references/01-stage.md)` and ``[lit2](assets/fixtures/README.md)`` untouched.
            Keep [external](https://epiaware.org/skills/) untouched.

            ```markdown
            [fenced](references/01-stage.md)
            [fenced-assets](assets/fixtures/README.md)
            ```
            """,
        )

        write(
            joinpath(sdir, "references", "01-stage.md"),
            """
            # Stage 1: Demo Reference

            Return to [router](../SKILL.md) or [section](../SKILL.md#overview).
            See [sibling](02-other.md#part) and [fixture readme](../assets/fixtures/README.md#schema).
            See [fixture dir](../assets/fixtures/data).
            Keep inline `[raw](../SKILL.md)` untouched.

            ```markdown
            [fenced-back](../SKILL.md)
            ```
            """,
        )

        write(
            joinpath(sdir, "references", "02-other.md"),
            """
            # Second Reference

            <!-- generated:start -->
            Short body.
            <!-- generated:end -->
            """,
        )

        written = render_skill_docs(tmp)
        @test length(written) == 3

        @testset "stale skill directories removed while index.md preserved" begin
            @test isfile(joinpath(out_dir, "index.md"))
            @test read(
                joinpath(out_dir, "index.md"),
                String
            ) == "# Skills Catalogue\n"
            @test !isdir(joinpath(out_dir, "stale-skill"))
        end

        @testset "SKILL.md rendered to index.md with EditURL, metadata, and rewritten links" begin
            idx = joinpath(out_dir, "demo-skill", "index.md")
            @test isfile(idx)
            txt = read(idx, String)
            @test !occursin("\n---\n", txt)
            @test !occursin("\nname: demo-skill\n", txt)
            @test occursin(
                "EditURL = \"https://github.com/EpiAware/skills/blob/main/skills/demo-skill/SKILL.md\"",
                txt,
            )
            @test occursin("# Demo Skill", txt)
            @test occursin(
                "Demo skill for testing rendered documentation pages.",
                txt
            )
            @test occursin("MIT", txt)
            @test occursin("[stage one](01-stage.md)", txt)
            @test occursin("[anchor](01-stage.md#step-2)", txt)
            @test occursin(
                "[fixtures readme](https://github.com/EpiAware/skills/blob/main/skills/demo-skill/assets/fixtures/README.md)",
                txt,
            )
            @test occursin(
                "[data dir](https://github.com/EpiAware/skills/tree/main/skills/demo-skill/assets/fixtures/data)",
                txt,
            )
            @test occursin("`[lit](references/01-stage.md)`", txt)
            @test occursin("``[lit2](assets/fixtures/README.md)``", txt)
            @test occursin("[external](https://epiaware.org/skills/)", txt)
            @test occursin("[fenced](references/01-stage.md)", txt)
            @test occursin("[fenced-assets](assets/fixtures/README.md)", txt)
        end

        @testset "references rendered as sibling pages with EditURL and rewritten links" begin
            ref1 = joinpath(out_dir, "demo-skill", "01-stage.md")
            @test isfile(ref1)
            txt = read(ref1, String)
            @test occursin(
                "EditURL = \"https://github.com/EpiAware/skills/blob/main/skills/demo-skill/references/01-stage.md\"",
                txt,
            )
            @test occursin("[router](index.md)", txt)
            @test occursin("[section](index.md#overview)", txt)
            @test occursin("[sibling](02-other.md#part)", txt)
            @test occursin(
                "[fixture readme](https://github.com/EpiAware/skills/blob/main/skills/demo-skill/assets/fixtures/README.md#schema)",
                txt,
            )
            @test occursin(
                "[fixture dir](https://github.com/EpiAware/skills/tree/main/skills/demo-skill/assets/fixtures/data)",
                txt,
            )
            @test occursin("`[raw](../SKILL.md)`", txt)
            @test occursin("[fenced-back](../SKILL.md)", txt)

            other = read(joinpath(out_dir, "demo-skill", "02-other.md"), String)
            @test occursin("Short body.", other)
            @test !occursin("generated:", other)
        end

        @testset "idempotent re-runs produce identical output" begin
            before = Dict(p => read(p, String) for p in written)
            written2 = render_skill_docs(tmp)
            @test written2 == written
            @test Dict(p => read(p, String) for p in written2) == before
        end
    end
end
