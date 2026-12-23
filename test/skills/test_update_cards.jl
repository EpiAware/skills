@testitem "package card generator (offline)" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @test_throws, @testset

    root = pkgdir(EpiAwareSkills)
    sandbox = Module(:CardsTestSandbox)
    Base.include(sandbox, joinpath(root, "dev", "update_cards.jl"))
    C = sandbox.Cards

    @testset "the repository's own cards" begin
        skill_dir = joinpath(root, "skills", "epiaware-packages")
        cards = C.card_files(joinpath(skill_dir, "references"))
        @test all(((repo, path),) -> basename(path) == C.card_name(repo), cards)
        skip_file = joinpath(root, "dev", "packages_without_card.toml")
        skipped = C.exceptions(skip_file)
        @test isdisjoint(keys(cards), keys(skipped))
        # Each has one generated part, which the script can replace.
        for path in values(cards)
            card = read(path, String)
            emptied = C.replace_block(card, C.START * C.STOP)
            @test first(split(emptied, C.START)) == first(split(card, C.START))
            @test last(split(emptied, C.STOP)) == last(split(card, C.STOP))
            @test occursin("## Gotchas", emptied)
        end
    end

    @testset "text taken from a package" begin
        @test C.card_name("ComposableTuringIDModels.jl") ==
            "composable-turing-id-models.md"
        readme = """
        # A.jl <img src="x">

        [![Badge](b)](c)

        *Tools for [Distributions.jl](https://d) that
        do one thing.* They do it well.
        """
        @test C.opening_sentence(readme) ==
            "Tools for Distributions.jl that do one thing."
        @test C.opening_sentence("# A\n") == ""
        extensions = Dict(
            "X" => "Optim", "Y" => ["Zed", "Bee"], "Z" => "Optim",
            "T" => ["Enzyme", "EnzymeTestUtils"],
        )
        project = Dict("extensions" => extensions)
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
        repo = "New.jl", licence = "MIT", version = v"0.2.0",
        purpose = "Does a | b.", docs = "https://new.epiaware.org/stable/",
        triggers = ["using Optim"],
    )

    @testset "only the generated part of a card changes" begin
        card = C.new_card(facts)
        @test occursin(C.UNWRITTEN, card) && occursin("`0.2.0`", card)
        written = replace(card, C.UNWRITTEN => "Written by hand")
        newer = merge(facts, (; version = v"0.3.0", triggers = String[]))
        block = C.render_block(newer)
        updated = C.replace_block(written, block)
        @test occursin("`0.3.0`", updated) && !occursin("Extensions", updated)
        @test last(split(updated, C.STOP)) == last(split(written, C.STOP))
        @test C.replace_block(updated, block) == updated
        for bad in ("no markers", C.STOP * C.START, card * card)
            @test_throws ErrorException C.replace_block(bad, block)
        end
        skill = """
        | T | P | C |
        | :- | :- | :- |
        | a | `A.jl` | [a.md](references/a.md) |

        After.
        """
        lines = split(C.add_row(skill, facts), '\n')
        @test lines[4] ==
            "| Does a \\| b | `New.jl` | [new.md](references/new.md) |"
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
            occursin("git/trees/t2", call) &&
                return "Project.toml\tp2\nREADME.md\tr\n"
            occursin("git/trees/main", call) &&
                return "Project.toml\tp\nREADME.md\tr\n"
            endswith(call, "blobs/p2") && return """
            name = "Old"
            uuid = "1"
            license = "GPL-3.0"
            """
            endswith(call, "blobs/p") && return "name = \"New\"\nuuid = \"2\"\n"
            endswith(call, "blobs/r") && return "# T\n\nDoes a thing.\n"
            occursin("license", call) && return "MIT\n"
            error("unexpected call: $call")
        end
    end
    function check(url)
        found = occursin("old", url) || endswith(url, "/dev/")
        return (; outcome = found ? :ok : :broken)
    end

    function with_repo(f)
        return mktempdir() do dir
            skill_dir = joinpath(dir, "skills", "epiaware-packages")
            refs = mkpath(joinpath(skill_dir, "references"))
            skip_file = joinpath(dir, "dev", "packages_without_card.toml")
            mkpath(dirname(skip_file))
            write(skip_file, "\"Kit.jl\" = \"A tool.\"\n")
            docs = "https://old.epiaware.org/stable/"
            old = C.new_card(merge(facts, (; repo = "Old.jl", docs = docs)))
            old = replace(old, C.UNWRITTEN => "By hand")
            write(joinpath(refs, "old.md"), old)
            write(joinpath(refs, "examples-a.md"), "Tested code.\n")
            row = "| a | `Old.jl` | [old.md](references/old.md) |\n"
            write(joinpath(skill_dir, "SKILL.md"), row)
            f(dir, refs)
        end
    end
    function snapshot(refs)
        files = [readdir(refs); joinpath("..", "SKILL.md")]
        return Dict(f => read(joinpath(refs, f), String) for f in files)
    end

    @testset "end to end with fixed inputs" begin
        with_repo() do dir, refs
            C.main(; gh = fake_gh(), check = check, root = dir, io = devnull)
            old = read(joinpath(refs, "old.md"), String)
            new = read(joinpath(refs, "new.md"), String)
            skill = read(joinpath(refs, "..", "SKILL.md"), String)
            for text in ("`0.2.0`", "GPL-3.0", "By hand")
                @test occursin(text, old)
            end
            @test occursin("none yet", new)
            @test occursin("new.epiaware.org/dev/", new)
            @test occursin("references/new.md", skill)
            @test sort(readdir(refs)) == ["examples-a.md", "new.md", "old.md"]
            before = snapshot(refs)
            C.main(; gh = fake_gh(), check = check, root = dir, io = devnull)
            @test snapshot(refs) == before
        end
    end

    @testset "a new package waits for its docs" begin
        with_repo() do dir, refs
            before = snapshot(refs)
            old_only(url) = (; outcome = occursin("old", url) ? :ok : :broken)
            log = IOBuffer()
            C.main(; gh = fake_gh(), check = old_only, root = dir, io = log)
            after = snapshot(refs)
            @test !haskey(after, "new.md")
            skill = joinpath("..", "SKILL.md")
            @test after[skill] == before[skill]
            @test occursin("`0.2.0`", after["old.md"])
            @test after["old.md"] != before["old.md"]
            @test occursin("New.jl has no published docs", String(take!(log)))
            # A card that exists must keep a working link.
            none(url) = (; outcome = :broken)
            now = snapshot(refs)
            @test_throws ErrorException C.main(;
                gh = fake_gh(), check = none, root = dir, io = devnull,
            )
            @test snapshot(refs) == now
        end
    end

    @testset "a failed read changes nothing" begin
        reads = (
            "orgs/", "JuliaRegistries", "git/trees", "git/blobs", "license",
        )
        for fail in reads
            with_repo() do dir, refs
                before = snapshot(refs)
                @test_throws ErrorException C.main(;
                    gh = fake_gh(; fail = fail), check = check, root = dir,
                    io = devnull,
                )
                @test snapshot(refs) == before
            end
        end
        with_repo() do dir, refs
            down(url) = (; outcome = :transient)
            @test_throws ErrorException C.main(;
                gh = fake_gh(), check = down, root = dir, io = devnull,
            )
        end
    end
end

@testitem "every package card is fully written" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    dir = joinpath(pkgdir(EpiAwareSkills), "skills", "epiaware-packages")
    refs = joinpath(dir, "references")
    for path in readdir(refs; join = true)
        @test !occursin("STILL TO WRITE", read(path, String))
    end
end
