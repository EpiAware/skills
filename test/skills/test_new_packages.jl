@testitem "packages without a card (offline)" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @test_throws, @testset

    root = pkgdir(EpiAwareSkills)
    sandbox = Module(:NewPackagesTestSandbox)
    Base.include(sandbox, joinpath(root, "dev", "check_new_packages.jl"))
    N = sandbox.NewPackages

    @testset "reads the repository's own cards and exceptions" begin
        cards = N.card_packages(joinpath(root, "skills", "epiaware-packages"))
        n_files = count(endswith(".md"), readdir(joinpath(root, "skills", "epiaware-packages", "references")))
        @test length(cards) == n_files
        @test "CensoredDistributions.jl" in cards
        @test "ScoringRules.jl" in cards
        skipped = N.exceptions(joinpath(root, "dev", "packages_without_card.toml"))
        @test haskey(skipped, "EpiAwarePackageTools.jl")
        @test isdisjoint(cards, keys(skipped))
    end

    @testset "a card without a GitHub line, or an exception without a reason, is an error" begin
        mktempdir() do dir
            mkdir(joinpath(dir, "references"))
            write(joinpath(dir, "references", "a.md"), "See https://github.com/EpiAware/B.jl\n")
            @test_throws ErrorException N.card_packages(dir)
            write(joinpath(dir, "references", "a.md"), "- GitHub: https://github.com/EpiAware/A.jl (MIT).\n")
            @test N.card_packages(dir) == Set(["A.jl"])
            path = joinpath(dir, "x.toml")
            write(path, "\"A.jl\" = \"\"\n")
            @test_throws ErrorException N.exceptions(path)
        end
    end

    @testset "comparison" begin
        @test N.packages_without_card(["C.jl", "B.jl", "A.jl", "Kit.jl"], Set(["A.jl"]), ["Kit.jl"]) ==
            ["B.jl", "C.jl"]
        @test isempty(N.packages_without_card(["A.jl"], Set(["A.jl"]), String[]))
        @test N.is_package("name = \"A\"\nuuid = \"1\"\n")
        @test !N.is_package("[deps]\n")
        @test !N.is_package("not toml =")
    end

    @testset "issue plan" begin
        body = N.issue_body(["A.jl"])
        @test occursin("[A.jl](https://github.com/EpiAware/A.jl)", body)
        @test N.plan(["A.jl"], nothing) == :open
        @test N.plan(["A.jl"], replace(body, "\n" => "\r\n")) == :nothing
        @test N.plan(["A.jl", "B.jl"], body) == :update
        @test N.plan(String[], body) == :close
        @test N.plan(String[], nothing) == :nothing
    end

    # A stand-in for `gh` that answers from fixed lists and records writes.
    function fake_gh(repos, open_issue; fail = "")
        writes = String[]
        gh = function (args...)
            call = join(args, " ")
            !isempty(fail) && occursin(fail, call) && error("HTTP 500")
            occursin("orgs/", call) && return join(keys(repos), "\n")
            m = match(r"repos/EpiAware/([^/ ]+)/contents(/Project\.toml)?", call)
            if m !== nothing
                text = repos[m.captures[1]]
                m.captures[2] === nothing || return text
                return isempty(text) ? "README.md" : "README.md\nProject.toml"
            end
            if occursin("state=open", call)
                return open_issue === nothing ? "" : "7"
            elseif endswith(call, "issues/7 --jq .body")
                return open_issue
            end
            push!(writes, call)
            return ""
        end
        return gh, writes
    end
    pkg = "name = \"P\"\nuuid = \"1\"\n"
    run_main(gh, args) = N.main(args; gh = gh, root = root, io = devnull)

    @testset "end to end with fixed lists" begin
        repos = Dict(
            "New.jl" => pkg, "CensoredDistributions.jl" => pkg,
            "EpiAwarePackageTools.jl" => pkg, "website" => "", "notes" => "[deps]\n",
        )
        gh, writes = fake_gh(repos, nothing)
        run_main(gh, String[])
        @test isempty(writes)
        run_main(gh, ["--apply"])
        @test length(writes) == 1
        @test occursin("New.jl", writes[1])
        @test !occursin("website", writes[1]) && !occursin("notes", writes[1])

        gh, writes = fake_gh(repos, N.issue_body(["New.jl"]))
        run_main(gh, ["--apply"])
        @test isempty(writes)

        gh, writes = fake_gh(repos, N.issue_body(["Old.jl"]))
        run_main(gh, ["--apply"])
        @test length(writes) == 1 && occursin("PATCH repos/EpiAware/skills/issues/7", writes[1])

        gh, writes = fake_gh(Dict("CensoredDistributions.jl" => pkg), N.issue_body(["New.jl"]))
        run_main(gh, ["--apply"])
        @test length(writes) == 2
        @test occursin("comments", writes[1]) && occursin("state=closed", writes[2])
    end

    @testset "a failed or empty listing changes nothing" begin
        for fail in ("orgs/", "contents", "state=open")
            gh, writes = fake_gh(Dict("New.jl" => pkg), N.issue_body(["Old.jl"]); fail = fail)
            @test_throws ErrorException run_main(gh, ["--apply"])
            @test isempty(writes)
        end
        gh, writes = fake_gh(Dict{String, String}(), N.issue_body(["Old.jl"]))
        @test_throws ErrorException run_main(gh, ["--apply"])
        @test isempty(writes)
        @test_throws ErrorException run_main(gh, ["--aply"])
    end
end
