# Lists EpiAware packages that have no card in `skills/epiaware-packages/`, and
# keeps one issue about them. Needs the GitHub CLI, `gh`.
# Not executed with live network requests during `Pkg.test()`.
#
# Usage:
#   julia dev/check_new_packages.jl            # print what would happen
#   julia dev/check_new_packages.jl --apply    # open, update or close the issue

module NewPackages

    using TOML: TOML

    const ORG = "EpiAware"
    const REPO = "EpiAware/skills"
    const BOT = "github-actions[bot]"
    const LABEL = "area:skills"
    const TITLE = "Packages without a card in epiaware-packages"
    # Marks the issue this script owns, so it finds that one and no other.
    const MARKER = "<!-- packages-without-card -->"
    const _CARD_RE = r"^- GitHub: `?https://github\.com/EpiAware/([A-Za-z0-9._-]+?)`?(?=[\s,;)]|$)"m

    _root() = dirname(@__DIR__)

    """
        card_packages(skill_dir) -> Set{String}

    Repository names that have a card, read from each card's `- GitHub:` line.
    Pages named `examples-*.md` are not cards.
    """
    function card_packages(skill_dir::AbstractString)::Set{String}
        names = Set{String}()
        dir = joinpath(skill_dir, "references")
        for file in readdir(dir; join = true)
            endswith(file, ".md") && !startswith(basename(file), "examples-") || continue
            m = match(_CARD_RE, read(file, String))
            m === nothing && error("No `- GitHub:` line naming an $ORG repository in $file")
            push!(names, m.captures[1])
        end
        return names
    end

    """
        exceptions(path) -> Dict{String, String}

    Packages that need no card, mapped to the reason. Each must give one.
    """
    function exceptions(path::AbstractString)::Dict{String, String}
        out = Dict{String, String}()
        for (name, reason) in TOML.parsefile(path)
            reason isa String && !isempty(strip(reason)) ||
                error("$name in $path needs a reason")
            out[name] = reason
        end
        return out
    end

    """
        is_package(project_toml) -> Bool

    Whether the text of a root `Project.toml` describes a Julia package.
    """
    function is_package(project_toml::AbstractString)::Bool
        project = TOML.tryparse(project_toml)
        return project isa AbstractDict && haskey(project, "name") && haskey(project, "uuid")
    end

    """
        packages_without_card(packages, cards, skipped) -> Vector{String}

    The sorted `packages` that have neither a card nor an exception.
    """
    function packages_without_card(packages, cards, skipped)::Vector{String}
        return sort!([String(p) for p in packages if !(p in cards) && !(p in skipped)])
    end

    """
        issue_body(missing_cards) -> String

    The text of the issue that lists `missing_cards`.
    """
    function issue_body(missing_cards::AbstractVector{<:AbstractString})::String
        lines = [
            "These packages have no card in `skills/epiaware-packages/`:",
            "",
            ("- [ ] [$p](https://github.com/$ORG/$p)" for p in missing_cards)...,
            "",
            "For each one, add a card and a row in the routing table of `SKILL.md`.",
            "If it needs no card, add it to `dev/packages_without_card.toml` with the reason.",
            "",
            "A weekly check updates this list, and closes the issue when nothing is missing.",
            "",
            MARKER,
        ]
        return join(lines, "\n")
    end

    """
        plan(missing_cards, open_body) -> Symbol

    What to do about the issue: `:open`, `:update`, `:close` or `:nothing`.
    `open_body` is the text of the open issue, or `nothing` when there is none.
    """
    function plan(missing_cards, open_body::Union{Nothing, AbstractString})::Symbol
        isempty(missing_cards) && return open_body === nothing ? :nothing : :close
        open_body === nothing && return :open
        same = strip(replace(open_body, "\r" => "")) == strip(issue_body(missing_cards))
        return same ? :nothing : :update
    end

    # GitHub access. Any failure other than a missing `Project.toml` stops the
    # run, so a partial answer never opens, changes or closes the issue.

    _gh(args...) = readchomp(`gh $(collect(String, args))`)

    function _org_repositories(gh)::Vector{String}
        out = gh(
            "api", "--paginate", "orgs/$ORG/repos?type=public&per_page=100",
            "--jq", ".[] | select(.archived or .fork | not) | .name",
        )
        names = String.(split(out, '\n'; keepempty = false))
        isempty(names) && error("GitHub listed no repositories for $ORG")
        return names
    end

    # The root file list answers "is there a Project.toml?" without having to
    # tell a missing file from a failed request.
    function _is_package(gh, name::AbstractString)::Bool
        files = split(gh("api", "repos/$ORG/$name/contents", "--jq", ".[].name"), '\n')
        "Project.toml" in files || return false
        return is_package(
            gh(
                "api", "-H", "Accept: application/vnd.github.raw+json",
                "repos/$ORG/$name/contents/Project.toml",
            ),
        )
    end

    # The number and text of the open issue, or `nothing` when there is none.
    function _open_issue(gh)
        number = gh(
            "api", "--method", "GET", "--paginate", "repos/$REPO/issues",
            "-f", "state=open", "-f", "creator=$BOT", "-F", "per_page=100",
            "--jq", ".[] | select(.pull_request | not) | select((.body // \"\") " *
                "| contains(\"$MARKER\")) | .number",
        )
        isempty(number) && return nothing
        # The oldest, should there ever be more than one.
        n = minimum(parse.(Int, split(number, '\n'; keepempty = false)))
        return (number = n, body = gh("api", "repos/$REPO/issues/$n", "--jq", ".body"))
    end

    function _apply(gh, action::Symbol, issue, missing_cards)
        if action == :open
            gh(
                "api", "repos/$REPO/issues", "-f", "title=$TITLE",
                "-f", "body=$(issue_body(missing_cards))", "-f", "labels[]=$LABEL",
            )
        elseif action == :update
            gh(
                "api", "-X", "PATCH", "repos/$REPO/issues/$(issue.number)",
                "-f", "body=$(issue_body(missing_cards))",
            )
        elseif action == :close
            gh(
                "api", "repos/$REPO/issues/$(issue.number)/comments",
                "-f", "body=Every package now has a card or a listed reason not to.",
            )
            gh("api", "-X", "PATCH", "repos/$REPO/issues/$(issue.number)", "-f", "state=closed")
        end
        return nothing
    end

    function main(args = copy(ARGS); gh = _gh, root = _root(), io = stdout)::Int
        all(==("--apply"), args) || error("Unknown option. The only option is --apply.")
        cards = card_packages(joinpath(root, "skills", "epiaware-packages"))
        skipped = keys(exceptions(joinpath(root, "dev", "packages_without_card.toml")))
        # Only repositories that could be reported need their files read.
        candidates = packages_without_card(_org_repositories(gh), cards, skipped)
        missing_cards = filter(name -> _is_package(gh, name), candidates)
        issue = _open_issue(gh)
        action = plan(missing_cards, issue === nothing ? nothing : issue.body)

        println(io, "Packages without a card: ", isempty(missing_cards) ? "none" : join(missing_cards, ", "))
        println(io, "Issue: ", action, issue === nothing ? "" : " (#$(issue.number))")
        if "--apply" in args
            _apply(gh, action, issue, missing_cards)
        else
            println(io, "Dry run: nothing changed.")
            action in (:open, :update) && println(io, "\n", issue_body(missing_cards))
        end
        return 0
    end

end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(NewPackages.main())
end
