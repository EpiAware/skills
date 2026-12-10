@testitem "epiaware-packages progressive disclosure and decoupling" tags = [:skills] begin
    using EpiAwareSkills
    using Test

    root = pkgdir(EpiAwareSkills)
    res = lint_skills_repo(root)
    @test res.ok
    @test isempty(res.errors)
    @test "epiaware-packages" in res.checked_skills

    skill_dir = joinpath(root, "skills", "epiaware-packages")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test isfile(skill_md)
    @test isdir(refs_dir)
    @test length(readlines(skill_md)) <= 42

    content = read(skill_md, String)
    fm_match = match(r"\A---\n(.*?)\n---\n"s, content)
    @test fm_match !== nothing
    frontmatter = fm_match.captures[1]

    @test occursin(r"^name:\s*epiaware-packages$"m, frontmatter)
    @test occursin(r"^license:\s*MIT$"m, frontmatter)
    @test occursin(r"Do not use"i, frontmatter)
    @test !occursin(r"^disable-model-invocation:"m, frontmatter)
    @test !occursin(r"^user-invocable:"m, frontmatter)

    # All 10 EpiAware packages get dedicated <= 25-line progressive-disclosure cards.
    expected_cards = Dict(
        "references/censored-distributions.md" => (
            "CensoredDistributions.jl",
            "https://censoreddistributions.epiaware.org/stable/",
        ),
        "references/composed-distributions.md" => (
            "ComposedDistributions.jl",
            "https://composeddistributions.epiaware.org/stable/",
        ),
        "references/convolved-distributions.md" => (
            "ConvolvedDistributions.jl",
            "https://convolveddistributions.epiaware.org/stable/",
        ),
        "references/modified-distributions.md" => (
            "ModifiedDistributions.jl",
            "https://modifieddistributions.epiaware.org/stable/",
        ),
        "references/lowered-distributions.md" => (
            "LoweredDistributions.jl",
            "https://lowereddistributions.epiaware.org/stable/",
        ),
        "references/reparameterised-distributions.md" => (
            "ReparameterisedDistributions.jl",
            "https://reparameteriseddistributions.epiaware.org/stable/",
        ),
        "references/distributions-inference.md" => (
            "DistributionsInference.jl",
            "https://distributionsinference.epiaware.org/stable/",
        ),
        "references/composable-recurrences.md" => (
            "ComposableRecurrences.jl",
            "https://composablerecurrences.epiaware.org/stable/",
        ),
        "references/composable-turing-id-models.md" => (
            "ComposableTuringIDModels.jl",
            "https://composableturingidmodels.epiaware.org/stable/",
        ),
        "references/scoring-rules.md" => (
            "ScoringRules.jl",
            "https://epiaware.org/ScoringRules.jl/stable/",
        ),
    )

    linked_files = Set{String}()
    for m in eachmatch(r"\]\((references/[^)]+)\)", content)
        rel = m.captures[1]
        push!(linked_files, rel)
        @test isfile(joinpath(skill_dir, rel))
        @test count(==('/'), rel) == 1
    end
    @test linked_files == Set(keys(expected_cards))

    actual_refs = Set(
        joinpath("references", f) for f in readdir(refs_dir) if endswith(f, ".md")
    )
    @test actual_refs == Set(keys(expected_cards))

    for (rel, (pkg_name, docs_url)) in expected_cards
        @test occursin(pkg_name, content)
        card_path = joinpath(skill_dir, rel)
        @test length(readlines(card_path)) <= 25
        card_text = read(card_path, String)
        @test !startswith(card_text, "---\n")
        @test occursin(pkg_name, card_text)
        @test occursin(docs_url, card_text)
        @test occursin("llms.txt", card_text)
        @test occursin("Pkg.status", card_text)
        @test occursin("@doc", card_text)
    end

    # Key stale-training gotchas are explicitly documented.
    di_text = read(joinpath(refs_dir, "distributions-inference.md"), String)
    @test occursin("exports nothing", di_text)
    @test occursin("DynamicPPL", di_text)
    @test occursin("Bijectors", di_text)
    @test occursin("Optim", di_text)

    sr_text = read(joinpath(refs_dir, "scoring-rules.md"), String)
    @test occursin("GPL-2.0-or-later", sr_text)
    @test occursin("epiaware.org/ScoringRules.jl/stable/", sr_text)

    # Verify every `using <Trigger>` mentioned in cards for installed EpiAware deps
    # is a real entry in that installed package's `[weakdeps]` table.
    function loaded_pkgdir(pkg_name::AbstractString)
        for (pkgid, mod) in Base.loaded_modules
            pkgid.name == pkg_name && return pkgdir(mod)
        end
        return nothing
    end

    function installed_weakdeps(pkg_name::AbstractString)
        dir = loaded_pkgdir(pkg_name)
        @test dir !== nothing
        toml_path = joinpath(dir, "Project.toml")
        weak = Set{String}()
        in_weakdeps = false
        for raw_line in eachline(toml_path)
            line = strip(raw_line)
            if startswith(line, "[")
                in_weakdeps = (line == "[weakdeps]")
                continue
            end
            if in_weakdeps
                m = match(r"^([A-Za-z0-9_]+)\s*=", line)
                m !== nothing && push!(weak, String(m.captures[1]))
            end
        end
        return weak
    end

    installed_cards = (
        ("CensoredDistributions", "censored-distributions.md"),
        ("ComposableRecurrences", "composable-recurrences.md"),
        ("ScoringRules", "scoring-rules.md"),
    )
    for (pkg_name, fname) in installed_cards
        weak = installed_weakdeps(pkg_name)
        card_text = read(joinpath(refs_dir, fname), String)
        for m in eachmatch(r"`using\s+([A-Za-z0-9_]+)`", card_text)
            trigger = String(m.captures[1])
            @test trigger in weak
        end
    end

    # Zero epiaware-tools.md files remain across all problem skills, and Stages 02/04 signpost epiaware-packages.
    problem_stages = (
        ("delay-distribution", "02-specification-and-scaling.md", "04-fit-and-diagnose.md"),
        ("rt-estimation", "02-specification.md", "04-fit-and-diagnose.md"),
        ("nowcasting", "02-specification-and-scaling.md", "04-fit-and-diagnose.md"),
        ("forecast-evaluation", "02-visual-criticism.md", "04-score-and-compare.md"),
    )
    for (domain, stage2, stage4) in problem_stages
        d_refs = joinpath(root, "skills", domain, "references")
        @test !isfile(joinpath(d_refs, "epiaware-tools.md"))
        @test !occursin("epiaware-tools.md", read(joinpath(root, "skills", domain, "SKILL.md"), String))
        @test occursin("epiaware-packages", read(joinpath(d_refs, stage2), String))
        @test occursin("epiaware-packages", read(joinpath(d_refs, stage4), String))
    end
end
