@testitem "epiaware-packages progressive disclosure and decoupling" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    skill_dir = joinpath(root, "skills", "epiaware-packages")
    skill_md = joinpath(skill_dir, "SKILL.md")
    refs_dir = joinpath(skill_dir, "references")

    @test length(readlines(skill_md)) <= 42

    content = read(skill_md, String)
    fm = EpiAwareSkills._parse_frontmatter(content)
    @test fm !== nothing
    @test occursin(r"Do not use"i, get(fm, "description", ""))

    # All 13 EpiAware packages get a dedicated card of at most 30 lines, of
    # which about 8 are generated.
    expected_cards = Dict(
        "references/censored-distributions.md" => (
            "CensoredDistributions.jl",
            "https://censoreddistributions.epiaware.org/stable/",
        ),
        "references/composed-distributions.md" => (
            "ComposedDistributions.jl",
            "https://composeddistributions.epiaware.org/dev/",
        ),
        "references/convolved-distributions.md" => (
            "ConvolvedDistributions.jl",
            "https://convolveddistributions.epiaware.org/stable/",
        ),
        "references/modified-distributions.md" => (
            "ModifiedDistributions.jl",
            "https://modifieddistributions.epiaware.org/dev/",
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
            "https://composablerecurrences.epiaware.org/dev/",
        ),
        "references/composable-turing-id-models.md" => (
            "ComposableTuringIDModels.jl",
            "https://composableturingidmodels.epiaware.org/stable/",
        ),
        "references/scoring-rules.md" => (
            "ScoringRules.jl",
            "https://epiaware.org/ScoringRules.jl/stable/",
        ),
        "references/composable-time-series.md" => (
            "ComposableTimeSeries.jl",
            "https://composabletimeseries.epiaware.org/dev/",
        ),
        "references/generation-time.md" => (
            "GenerationTime.jl",
            "https://generationtime.epiaware.org/dev/",
        ),
        "references/reproduction-number.md" => (
            "ReproductionNumber.jl",
            "https://reproductionnumber.epiaware.org/dev/",
        ),
    )
    # Example pages hold code that is too long for a card.
    example_pages = (
        "references/examples-counts.md",
        "references/examples-delays.md",
    )

    actual_refs = Set(
        "references/$f" for f in readdir(refs_dir) if endswith(f, ".md")
    )
    @test actual_refs == union(keys(expected_cards), example_pages)

    # Packages the examples may load: those with a card, and these.
    known = Set(chopsuffix(name, ".jl") for (name, _) in values(expected_cards))
    union!(
        known, (
            "Bijectors", "Distributions", "ForwardDiff", "LogDensityProblems",
            "Optim", "Random", "Statistics", "Wren",
        )
    )
    # The package at the front of `X`, `X: a, b` or `X as Y`.
    loaded(ex) = Meta.isexpr(ex, (:(:), :as)) ? loaded(ex.args[1]) :
        string(ex.args[1])

    for rel in example_pages
        @test occursin(rel, content)
        page = read(joinpath(skill_dir, rel), String)
        @test !startswith(page, "---\n")
        blocks = [m[1] for m in eachmatch(r"```julia\n(.*?)```"s, page)]
        @test !isempty(blocks)
        # TODO: run the blocks here once every package they load is registered.
        # Until then, check that they parse and load only known packages.
        for block in blocks
            parsed = Meta.parseall(block)
            bad(ex) = Meta.isexpr(ex, (:error, :incomplete))
            @test !any(bad, parsed.args)
            for ex in parsed.args
                Meta.isexpr(ex, (:using, :import)) || continue
                @test issubset(loaded.(ex.args), known)
            end
        end
        @test all(<=(85), length.(split(join(blocks), '\n')))
    end

    for (rel, (pkg_name, docs_url)) in expected_cards
        @test occursin(pkg_name, content)
        card_path = joinpath(skill_dir, rel)
        @test length(readlines(card_path)) <= 30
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
    @test occursin("import these by name", lowercase(di_text))
    @test occursin("from_inference", di_text)
    @test occursin("Wren", di_text)
    @test occursin("DynamicPPL", di_text)
    @test occursin("Bijectors", di_text)
    @test occursin("Optim", di_text)

    sr_text = read(joinpath(refs_dir, "scoring-rules.md"), String)
    @test occursin("GPL-2.0-or-later", sr_text)
    @test occursin("epiaware.org/ScoringRules.jl/stable/", sr_text)

    # Verify every `using <Trigger>` mentioned in cards for installed EpiAware
    # deps is a real entry in that installed package's `[weakdeps]` table.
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

    # Zero epiaware-tools.md files remain across all problem skills, and Stage 2
    # signposts epiaware-packages.
    problem_stages = (
        ("delay-distribution", "02-specification-and-scaling.md"),
        ("rt-estimation", "02-specification.md"),
        ("nowcasting", "02-specification-and-scaling.md"),
        ("forecast-evaluation", "02-visual-criticism.md"),
    )
    for (domain, stage2) in problem_stages
        d_refs = joinpath(root, "skills", domain, "references")
        @test !isfile(joinpath(d_refs, "epiaware-tools.md"))
        @test !occursin(
            "epiaware-tools.md",
            read(joinpath(root, "skills", domain, "SKILL.md"), String)
        )
        @test occursin(
            "epiaware-packages",
            read(joinpath(d_refs, stage2), String)
        )
    end
end
