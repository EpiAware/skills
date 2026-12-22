@testitem "package card generator (offline)" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @test_throws, @testset

    root = pkgdir(EpiAwareSkills)
    sandbox = Module(:CardsTestSandbox)
    Base.include(sandbox, joinpath(root, "dev", "update_cards.jl"))
    C = sandbox.Cards

    @testset "the repository's own cards" begin
        cards = C.card_files(joinpath(root, "skills", "epiaware-packages", "references"))
        @test all(repo -> basename(cards[repo]) == C.card_name(repo), keys(cards))
        skipped = C.exceptions(joinpath(root, "dev", "packages_without_card.toml"))
        @test isdisjoint(keys(cards), keys(skipped))
        # Each has one generated part, which the script can replace.
        for path in values(cards)
            card = read(path, String)
            @test occursin("## Gotchas", C.replace_block(card, C.START * C.STOP))
        end
        # A new card cannot merge until its hand-written parts are written.
        @test !any(path -> occursin(C.UNWRITTEN, read(path, String)), values(cards))
    end

    @testset "text taken from a package" begin
        @test C.card_name("ComposableTuringIDModels.jl") == "composable-turing-id-models.md"
        readme = """
        # A.jl <img src="x">

        [![Badge](b)](c)

        *Tools for [Distributions.jl](https://d) that
        do one thing.* They do it well.
        """
        @test C.opening_sentence(readme) == "Tools for Distributions.jl that do one thing."
        @test C.opening_sentence("# A\n") == ""
        project = Dict("extensions" => Dict("X" => "Optim", "Y" => ["Zed", "Bee"], "Z" => "Optim", "T" => ["Enzyme", "EnzymeTestUtils"]))
        @test C.extension_triggers(project) == ["using Bee, Zed", "using Optim"]
    end

    @testset "the docs site does not show the markers" begin
        mktempdir() do dir
            pages = EpiAwareSkills.render_skill_docs(root; out_dir = dir)
            text = join(read.(pages, String))
            @test occursin("Registered version", text)
            @test !occursin("generated:", text)
        end
    end

    facts = (;
        repo = "New.jl", licence = "MIT", version = v"0.2.0", purpose = "Does a | b.",
        docs = "https://new.epiaware.org/stable/", triggers = ["using Optim"],
    )

    @testset "only the generated part of a card changes" begin
        card = C.new_card(facts)
        @test occursin(C.UNWRITTEN, card) && occursin("`0.2.0`", card)
        written = replace(card, C.UNWRITTEN => "Written by hand")
        block = C.render_block(merge(facts, (; version = v"0.3.0", triggers = String[])))
        updated = C.replace_block(written, block)
        @test occursin("`0.3.0`", updated) && !occursin("Extensions", updated)
        @test last(split(updated, C.STOP)) == last(split(written, C.STOP))
        @test C.replace_block(updated, block) == updated
        for bad in ("no markers", C.STOP * C.START, card * card)
            @test_throws ErrorException C.replace_block(bad, block)
        end
        skill = "| T | P | C |\n| :- | :- | :- |\n| a | `A.jl` | [a.md](references/a.md) |\n\nAfter.\n"
        lines = split(C.add_row(skill, facts), '\n')
        @test lines[4] == "| Does a \\| b | `New.jl` | [new.md](references/new.md) |"
        @test lines[5:6] == ["", "After."]
    end

    # A stand-in for GitHub: `Old.jl` has a card, `New.jl` does not, and `site`
    # is not a package. `Old.jl` 0.2.0 is registered, and 0.3.0 was yanked.
    function fake_gh(; fail = "")
        return function (args...)
            call = join(args, " ")
            !isempty(fail) && occursin(fail, call) && error("HTTP 500")
            occursin("orgs/", call) && return "Old.jl\nNew.jl\nsite\nKit.jl\n"
            occursin("/O/Old/", call) && return """
            ["0.2.0"]
            git-tree-sha1 = "t2"
            ["0.3.0"]
            git-tree-sha1 = "t3"
            yanked = true
            """
            occursin("JuliaRegistries", call) && return nothing
            occursin("site/git/trees", call) && return "README.md\tr\n"
            occursin("git/trees/t2", call) && return "Project.toml\tp2\nREADME.md\tr\n"
            occursin("git/trees/main", call) && return "Project.toml\tp\nREADME.md\tr\n"
            endswith(call, "blobs/p2") && return "name = \"Old\"\nuuid = \"1\"\nlicense = \"GPL-3.0\"\n"
            endswith(call, "blobs/p") && return "name = \"New\"\nuuid = \"2\"\n"
            endswith(call, "blobs/r") && return "# T\n\nDoes a thing.\n"
            occursin("license", call) && return "MIT\n"
            error("unexpected call: $call")
        end
    end
    check(url) = (; outcome = occursin("old", url) || endswith(url, "/dev/") ? :ok : :broken)

    function with_repo(f)
        return mktempdir() do dir
            refs = mkpath(joinpath(dir, "skills", "epiaware-packages", "references"))
            mkpath(joinpath(dir, "dev"))
            write(joinpath(dir, "dev", "packages_without_card.toml"), "\"Kit.jl\" = \"A tool.\"\n")
            old = merge(facts, (; repo = "Old.jl", docs = "https://old.epiaware.org/stable/"))
            write(joinpath(refs, "old.md"), replace(C.new_card(old), C.UNWRITTEN => "By hand"))
            write(joinpath(refs, "examples-a.md"), "Tested code.\n")
            write(joinpath(refs, "..", "SKILL.md"), "| a | `Old.jl` | [old.md](references/old.md) |\n")
            f(dir, refs)
        end
    end
    snapshot(refs) = Dict(f => read(joinpath(refs, f), String) for f in [readdir(refs); "../SKILL.md"])

    @testset "end to end with fixed inputs" begin
        with_repo() do dir, refs
            C.main(; gh = fake_gh(), check = check, root = dir, io = devnull)
            old, new = read(joinpath(refs, "old.md"), String), read(joinpath(refs, "new.md"), String)
            @test occursin("`0.2.0`", old) && occursin("GPL-3.0", old) && occursin("By hand", old)
            @test occursin("none yet", new) && occursin("new.epiaware.org/dev/", new)
            @test occursin("references/new.md", read(joinpath(refs, "..", "SKILL.md"), String))
            @test sort(readdir(refs)) == ["examples-a.md", "new.md", "old.md"]
            before = snapshot(refs)
            C.main(; gh = fake_gh(), check = check, root = dir, io = devnull)
            @test snapshot(refs) == before
        end
    end

    @testset "a failed read changes nothing" begin
        for fail in ("orgs/", "JuliaRegistries", "git/trees", "git/blobs", "license")
            with_repo() do dir, refs
                before = snapshot(refs)
                @test_throws ErrorException C.main(;
                    gh = fake_gh(; fail = fail), check = check, root = dir, io = devnull,
                )
                @test snapshot(refs) == before
            end
        end
        with_repo() do dir, refs
            down(url) = (; outcome = :transient)
            @test_throws ErrorException C.main(; gh = fake_gh(), check = down, root = dir, io = devnull)
        end
    end
end
