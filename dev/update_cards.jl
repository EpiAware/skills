# Updates the generated part of each card in `skills/epiaware-packages/`, and
# starts a card for each EpiAware package that has none. Needs `gh`.
# Not executed with live network requests during `Pkg.test()`.
#
# Usage: julia dev/update_cards.jl     # edits the files in place
#
# Only the text between the `generated` markers is ever replaced. The rest of a
# card is written by hand, and a new card says what is still to write.

module Cards

    using TOML: TOML

    include("audit_epiaware_urls.jl")

    const ORG = "EpiAware"
    const START = "<!-- generated:start -->"
    const STOP = "<!-- generated:end -->"
    # A card that still holds this fails the tests, so it cannot merge.
    const UNWRITTEN = "STILL TO WRITE"
    const _GITHUB_RE = r"^- GitHub: `?https://github\.com/EpiAware/([A-Za-z0-9._-]+?)`?(?=[\s,;)]|$)"m
    const _DOCS_RE = r"^- [^\n]*?`?(https://[^\s`]*epiaware\.org/[^\s`]*?)(?:stable|dev)/"m

    """
        card_files(refs_dir) -> Dict{String, String}

    The path of each card by repository name. `examples-*.md` pages are not cards.
    """
    function card_files(refs_dir::AbstractString)::Dict{String, String}
        cards = Dict{String, String}()
        for path in readdir(refs_dir; join = true)
            endswith(path, ".md") && !startswith(basename(path), "examples-") || continue
            m = match(_GITHUB_RE, read(path, String))
            m === nothing && error("No `- GitHub:` line naming an $ORG repository in $path")
            cards[m.captures[1]] = path
        end
        return cards
    end

    "Packages that need no card, mapped to the reason each must give."
    function exceptions(path::AbstractString)::Dict{String, String}
        out = Dict{String, String}()
        for (name, reason) in TOML.parsefile(path)
            reason isa String && !isempty(strip(reason)) || error("$name in $path needs a reason")
            out[name] = reason
        end
        return out
    end

    "The card file name for a package: `ReproductionNumber.jl` gives `reproduction-number.md`."
    function card_name(repo::AbstractString)::String
        s = replace(chopsuffix(repo, ".jl"), r"([a-z0-9])([A-Z])" => s"\1-\2")
        return lowercase(replace(s, r"([A-Z]+)([A-Z][a-z])" => s"\1-\2")) * ".md"
    end

    "The first sentence of a README's opening paragraph, as plain text."
    function opening_sentence(readme::AbstractString)::String
        text = replace(readme, r"<!--.*?-->"s => "", r"^```.*?^```"ms => "")
        for paragraph in split(text, r"\n\s*\n")
            p = strip(paragraph)
            (isempty(p) || occursin(r"^(#|<|\||[-*] |>|!?\[!?\[|!\[)", p)) && continue
            p = replace(p, r"\[([^\]]*)\]\([^)]*\)" => s"\1", r"\s+" => " ", "**" => "")
            p = strip(first(split(p, r"(?<=[.!?]|[.!?][*_])\s+(?=[A-Z*_`])"; limit = 2)), ['*', '_', ' '])
            return endswith(p, '.') ? p : p * "."
        end
        return ""
    end

    """
        extension_triggers(project) -> Vector{String}

    The `using` line for each extension, from a parsed `Project.toml`. Extensions
    that need a testing package are left out, as users do not load those.
    """
    function extension_triggers(project::AbstractDict)::Vector{String}
        triggers = [t isa String ? [t] : t for t in values(get(project, "extensions", Dict()))]
        filter!(t -> !any(p -> p == "Test" || endswith(p, "TestUtils"), t), triggers)
        return sort!(unique("using " * join(sort(t), ", ") for t in triggers))
    end

    """
        render_block(facts) -> String

    The generated part of a card, markers included.
    """
    function render_block(f)::String
        pkg = chopsuffix(f.repo, ".jl")
        version = f.version === nothing ? "none yet, so this describes `main`" : "`$(f.version)`"
        lines = [
            START, f.purpose, "",
            "- Docs: `$(f.docs)` (`llms.txt` when published).",
            "- GitHub: `https://github.com/$ORG/$(f.repo)` ($(f.licence) licence).",
            "- Registered version: $version; check yours with `Pkg.status(\"$pkg\")`, " *
                "and look names up with `@doc` and `names($pkg)`.",
        ]
        isempty(f.triggers) || push!(
            lines, "- Extensions load with " * join(("`$t`" for t in f.triggers), ", ", " or ") * ".",
        )
        return join([lines; STOP], "\n")
    end

    "Replace the generated part of `card`, and nothing else."
    function replace_block(card::AbstractString, block::AbstractString)::String
        parts = split(card, START)
        length(parts) == 2 && count(STOP, card) == 1 && occursin(STOP, parts[2]) ||
            error("A card needs one `$START` followed by one `$STOP`")
        return parts[1] * block * split(parts[2], STOP)[2]
    end

    "A new card, with its two hand-written parts still to write."
    function new_card(f)::String
        return """
        # `$(f.repo)`

        $(render_block(f))

        ## When to Use It

        $UNWRITTEN: when to use this package and not a neighbour, and the calls to start from.

        ## Gotchas

        $UNWRITTEN: what a user would get wrong.
        """
    end

    "Add a row for a new package to the end of the routing table in `SKILL.md`."
    function add_row(skill::AbstractString, f)::String
        file = card_name(f.repo)
        row = "| $(replace(chopsuffix(f.purpose, "."), "|" => "\\|")) | `$(f.repo)` | [$file](references/$file) |"
        lines = split(skill, '\n')
        last_row = findlast(l -> startswith(l, "|") && occursin("](references/", l), lines)
        last_row === nothing && error("No routing table found in SKILL.md")
        return join(insert!(lines, last_row + 1, row), "\n")
    end

    # Reading GitHub. A missing file gives `nothing`. Any other failure stops
    # the run, so a partial answer never changes a card.
    function _gh(args...)
        out, err = IOBuffer(), IOBuffer()
        ok = success(pipeline(`gh api $(collect(String, args))`; stdout = out, stderr = err))
        ok && return String(take!(out))
        message = String(take!(err))
        occursin("HTTP 404", message) && return nothing
        error("gh api $(join(args, ' ')) failed: $message")
    end

    # The newest registered version that is not yanked, and its source tree.
    function _registered(gh, pkg)
        path = "repos/JuliaRegistries/General/contents/$(uppercase(pkg[1]))/$pkg/Versions.toml"
        text = gh("-H", "Accept: application/vnd.github.raw+json", path)
        text === nothing && return nothing
        found = [(VersionNumber(v), d["git-tree-sha1"]) for (v, d) in TOML.parse(text) if !get(d, "yanked", false)]
        return isempty(found) ? nothing : maximum(found)
    end

    # Where the docs are. A package with no card may have none yet: `nothing`.
    function _docs_root(repo, card, check)
        m = card === nothing ? nothing : match(_DOCS_RE, card)
        base = m === nothing ? "https://$(lowercase(chopsuffix(repo, ".jl"))).epiaware.org/" : m.captures[1]
        for root in (base * "stable/", base * "dev/")
            outcome = check(root).outcome
            outcome == :ok && return root
            outcome == :transient && error("Could not check $root")
        end
        card === nothing && return nothing
        error("No docs found for $repo under $base")
    end

    """
        read_facts(gh, check, repo, card) -> NamedTuple or nothing

    What a card says about `repo`, or `nothing` when it is not a Julia package.
    `card` is the current text of its card, if it has one.
    """
    function read_facts(gh, check, repo, card)
        registered = _registered(gh, chopsuffix(repo, ".jl"))
        tree = registered === nothing ? "main" : registered[2]
        listing = gh("repos/$ORG/$repo/git/trees/$tree", "--jq", ".tree[] | [.path, .sha] | @tsv")
        listing === nothing && return nothing
        shas = Dict(split(l, '\t') for l in split(listing, '\n'; keepempty = false))
        blob(name) = gh("-H", "Accept: application/vnd.github.raw+json", "repos/$ORG/$repo/git/blobs/$(shas[name])")
        haskey(shas, "Project.toml") || return nothing
        project = TOML.parse(blob("Project.toml"))
        haskey(project, "name") && haskey(project, "uuid") || return nothing
        licence = get(project, "license") do
            strip(gh("repos/$ORG/$repo", "--jq", ".license.spdx_id // \"unstated\""))
        end
        return (;
            repo, licence, version = registered === nothing ? nothing : registered[1],
            purpose = haskey(shas, "README.md") ? opening_sentence(blob("README.md")) : "",
            docs = _docs_root(repo, card, check), triggers = extension_triggers(project),
        )
    end

    function main(;
            gh = _gh, check = EpiawareUrlAudit.check_url_with_retries,
            root = dirname(@__DIR__), io = stdout,
        )
        skill_dir = joinpath(root, "skills", "epiaware-packages")
        cards = card_files(joinpath(skill_dir, "references"))
        skipped = exceptions(joinpath(root, "dev", "packages_without_card.toml"))
        listing = gh(
            "--paginate", "orgs/$ORG/repos?type=public&per_page=100",
            "--jq", ".[] | select(.archived or .fork | not) | .name",
        )
        repos = String.(split(something(listing, ""), '\n'; keepempty = false))
        isempty(repos) && error("GitHub listed no repositories for $ORG")

        # Everything is read before anything is written.
        writes = Pair{String, String}[]
        skill_path = joinpath(skill_dir, "SKILL.md")
        skill = read(skill_path, String)
        for repo in sort(union(repos, keys(cards)))
            haskey(skipped, repo) && continue
            card = haskey(cards, repo) ? read(cards[repo], String) : nothing
            facts = read_facts(gh, check, repo, card)
            if card !== nothing
                facts === nothing && error("$repo has a card but is not a readable package")
                text = replace_block(card, render_block(facts))
                text == card || push!(writes, cards[repo] => text)
            elseif facts !== nothing && facts.docs === nothing
                println(io, "::warning::$repo has no published docs, so no card was started")
            elseif facts !== nothing
                push!(writes, joinpath(skill_dir, "references", card_name(repo)) => new_card(facts))
                skill = add_row(skill, facts)
            end
        end
        skill == read(skill_path, String) || push!(writes, skill_path => skill)
        for (path, text) in writes
            println(io, isfile(path) ? "updated " : "new ", relpath(path, root))
            write(path, text)
        end
        isempty(writes) && println(io, "Every card is up to date.")
        return nothing
    end

end

if abspath(PROGRAM_FILE) == @__FILE__
    Cards.main()
end
