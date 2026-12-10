# Maintainer and scheduled CI audit for `skills/epiaware-packages/` documentation URLs.
# Not executed with live network requests during `Pkg.test()`.
#
# Usage:
#   julia dev/audit_epiaware_urls.jl
#   julia dev/audit_epiaware_urls.jl --allow-transient --summary-file "$GITHUB_STEP_SUMMARY"

module EpiawareUrlAudit

    using Downloads: Downloads

    const TRANSIENT_STATUSES = (408, 429, 500, 502, 503, 504)

    const _EPIAWE_URL_RE = r"https://(?:[A-Za-z0-9-]+\.)*epiaware\.org/[^\s`'\"<>()\[\]]+"
    const _STABLE_PREFIX_RE = r"^(https://(?:[A-Za-z0-9-]+\.)*epiaware\.org/(?:[^?#]*/)?stable)(?:/|$|#|\?)"

    struct UrlReference
        file::String
        url::String
    end

    struct UrlCheckResult
        url::String
        status::Union{Nothing, Int}
        outcome::Symbol
        attempts::Int
        error::Union{Nothing, String}
    end

    struct AuditReport
        skill_dir::String
        references::Vector{UrlReference}
        stable_results::Vector{UrlCheckResult}
        llms_results::Vector{UrlCheckResult}
    end

    struct CliOptions
        skill_dir::String
        retries::Int
        retry_delay::Float64
        timeout::Float64
        allow_transient::Bool
        require_llms::Bool
        summary_file::Union{Nothing, String}
        show_help::Bool
    end

    function _default_skill_dir()::String
        return joinpath(dirname(@__DIR__), "skills", "epiaware-packages")
    end

    """
        is_transient_status(status::Union{Nothing, Int}) -> Bool

    Return `true` when `status` represents a transient network or server failure
    (`nothing` or one of `408, 429, 500, 502, 503, 504`).
    """
    function is_transient_status(status::Union{Nothing, Int})::Bool
        return status === nothing || status in TRANSIENT_STATUSES
    end

    """
        classify_status(status::Union{Nothing, Int}) -> Symbol

    Classify an HTTP status code as `:ok` (`200`), `:transient`, or `:broken`.
    """
    function classify_status(status::Union{Nothing, Int})::Symbol
        status == 200 && return :ok
        return is_transient_status(status) ? :transient : :broken
    end

    """
        llms_txt_url(stable_url::AbstractString) -> String

    Derive the package root `/stable/llms.txt` URL from an `epiaware.org` `stable/` URL.
    """
    function llms_txt_url(stable_url::AbstractString)::String
        m = match(_STABLE_PREFIX_RE, stable_url)
        if m === nothing
            throw(ArgumentError("URL does not contain a /stable path segment: $stable_url"))
        end
        return string(m.captures[1], "/llms.txt")
    end

    """
        extract_epiaware_stable_urls(skill_dir::AbstractString) -> Vector{UrlReference}

    Walk Markdown files under `skill_dir` and return sorted, unique `(file, url)`
    references for every `https://*.epiaware.org/...` and `https://epiaware.org/...`
    `stable/` URL. Relative file paths always use POSIX `/` separators.
    """
    function extract_epiaware_stable_urls(skill_dir::AbstractString)::Vector{UrlReference}
        isdir(skill_dir) || throw(ArgumentError("Skill directory not found: $skill_dir"))
        seen = Set{Tuple{String, String}}()
        refs = UrlReference[]
        for (dir, dirs, filenames) in walkdir(skill_dir)
            sort!(dirs)
            for fname in sort(filenames)
                endswith(lowercase(fname), ".md") || continue
                path = joinpath(dir, fname)
                rel = replace(relpath(path, skill_dir), '\\' => '/')
                text = read(path, String)
                for m in eachmatch(_EPIAWE_URL_RE, text)
                    url = String(rstrip(m.match, ('.', ',', ';', ':')))
                    occursin(_STABLE_PREFIX_RE, url) || continue
                    key = (rel, url)
                    if !(key in seen)
                        push!(seen, key)
                        push!(refs, UrlReference(rel, url))
                    end
                end
            end
        end
        sort!(refs; by = r -> (r.url, r.file))
        return refs
    end

    """
        default_fetch(url::AbstractString; timeout::Real = 20.0)

    Perform an HTTP `GET` request using Julia's `Downloads` stdlib, discarding the
    response body and returning `(; status, error)`.
    """
    function default_fetch(
            url::AbstractString;
            timeout::Real = 20.0,
        )::NamedTuple{(:status, :error), Tuple{Union{Nothing, Int}, Union{Nothing, String}}}
        try
            resp = Downloads.request(
                url;
                method = "GET",
                output = devnull,
                throw = false,
                timeout = Float64(timeout),
            )
            if resp isa Downloads.Response
                return (status = Int(resp.status), error = nothing)
            end
            status = resp.response.status == 0 ? nothing : Int(resp.response.status)
            msg = isempty(resp.message) ? "Request failed" : String(resp.message)
            return (status = status, error = msg)
        catch err
            return (status = nothing, error = sprint(showerror, err))
        end
    end

    """
        check_url_with_retries(url::AbstractString; kwargs...) -> UrlCheckResult

    Check `url` up to `retries` attempts, applying exponential backoff only on
    transient failures (`nothing`, `408`, `429`, `500`, `502`, `503`, `504`).
    """
    function check_url_with_retries(
            url::AbstractString;
            fetcher = default_fetch,
            retries::Int = 3,
            retry_delay::Real = 2.0,
            timeout::Real = 20.0,
            sleep_fn = sleep,
        )::UrlCheckResult
        retries >= 1 || throw(ArgumentError("retries must be >= 1, got $retries"))
        retry_delay >= 0 || throw(ArgumentError("retry_delay must be >= 0, got $retry_delay"))
        timeout > 0 || throw(ArgumentError("timeout must be > 0, got $timeout"))

        last_status::Union{Nothing, Int} = nothing
        last_error::Union{Nothing, String} = nothing
        for attempt in 1:retries
            res = fetcher(url; timeout = Float64(timeout))
            status = res.status === nothing ? nothing : Int(res.status)
            err = res.error === nothing ? nothing : String(res.error)
            outcome = classify_status(status)
            if outcome != :transient || attempt == retries
                return UrlCheckResult(String(url), status, outcome, attempt, err)
            end
            last_status = status
            last_error = err
            sleep_fn(Float64(retry_delay) * 2.0^(attempt - 1))
        end
        return UrlCheckResult(String(url), last_status, :transient, retries, last_error)
    end

    """
        audit_epiaware_urls(skill_dir::AbstractString; kwargs...) -> AuditReport

    Extract every `epiaware.org` `stable/` URL from `skill_dir`, verify HTTP 200 on
    each unique URL, and check `/stable/llms.txt` availability per package site.
    """
    function audit_epiaware_urls(
            skill_dir::AbstractString = _default_skill_dir();
            fetcher = default_fetch,
            retries::Int = 3,
            retry_delay::Real = 2.0,
            timeout::Real = 20.0,
            sleep_fn = sleep,
        )::AuditReport
        refs = extract_epiaware_stable_urls(skill_dir)
        unique_stable = sort!(collect(Set(r.url for r in refs)))
        unique_llms = sort!(collect(Set(llms_txt_url(u) for u in unique_stable)))

        stable_results = UrlCheckResult[
            check_url_with_retries(
                u;
                fetcher = fetcher,
                retries = retries,
                retry_delay = retry_delay,
                timeout = timeout,
                sleep_fn = sleep_fn,
            ) for u in unique_stable
        ]
        llms_results = UrlCheckResult[
            check_url_with_retries(
                u;
                fetcher = fetcher,
                retries = retries,
                retry_delay = retry_delay,
                timeout = timeout,
                sleep_fn = sleep_fn,
            ) for u in unique_llms
        ]
        return AuditReport(String(skill_dir), refs, stable_results, llms_results)
    end

    """
        exit_code(report::AuditReport; allow_transient::Bool = false, require_llms::Bool = false) -> Int

    Compute the CLI exit code for `report`:
    - `0`: all required checks passed (or only transient errors occurred with `allow_transient = true`)
    - `1`: zero stable URLs found or at least one permanent non-200 failure
    - `2`: only transient failures occurred and `allow_transient = false`
    """
    function exit_code(
            report::AuditReport;
            allow_transient::Bool = false,
            require_llms::Bool = false,
        )::Int
        isempty(report.stable_results) && return 1
        any(r -> r.outcome == :broken, report.stable_results) && return 1
        if require_llms && any(r -> r.outcome == :broken, report.llms_results)
            return 1
        end
        has_transient = any(r -> r.outcome == :transient, report.stable_results) ||
            (require_llms && any(r -> r.outcome == :transient, report.llms_results))
        if has_transient
            return allow_transient ? 0 : 2
        end
        return 0
    end

    function _status_cell(r::UrlCheckResult)::String
        return r.status === nothing ? "error" : string(r.status)
    end

    function _sources_by_url(refs::Vector{UrlReference})::Dict{String, Vector{String}}
        by_url = Dict{String, Vector{String}}()
        for r in refs
            list = get!(Vector{String}, by_url, r.url)
            push!(list, r.file)
        end
        return by_url
    end

    """
        format_report(report::AuditReport; allow_transient::Bool = false) -> String

    Render `report` as a Markdown summary suitable for stdout or `GITHUB_STEP_SUMMARY`.
    """
    function format_report(report::AuditReport; allow_transient::Bool = false)::String
        n_stable = length(report.stable_results)
        n_ok = count(r -> r.outcome == :ok, report.stable_results)
        n_broken = count(r -> r.outcome == :broken, report.stable_results)
        n_transient = count(r -> r.outcome == :transient, report.stable_results)

        n_llms = length(report.llms_results)
        n_llms_ok = count(r -> r.outcome == :ok, report.llms_results)
        n_llms_missing = count(r -> r.outcome == :broken, report.llms_results)
        n_llms_transient = count(r -> r.outcome == :transient, report.llms_results)

        sources = _sources_by_url(report.references)
        io = IOBuffer()
        println(io, "## epiaware-packages URL and llms.txt audit")
        println(io)
        println(
            io,
            "- Stable URLs: ",
            n_ok,
            "/",
            n_stable,
            " HTTP 200 (",
            n_broken,
            " broken, ",
            n_transient,
            " transient)",
        )
        println(
            io,
            "- `llms.txt` endpoints: ",
            n_llms_ok,
            "/",
            n_llms,
            " available (",
            n_llms_missing,
            " not published, ",
            n_llms_transient,
            " transient)",
        )

        if n_transient > 0
            mode = allow_transient ? "non-blocking (`--allow-transient`)" : "failing"
            println(io, "- Warning: ", n_transient, " transient network error(s) (", mode, ")")
        end

        println(io)
        println(io, "### Stable documentation URLs")
        println(io)
        println(io, "| URL | Status | Outcome | Attempts | Sources |")
        println(io, "| :--- | :--- | :--- | ---: | :--- |")
        for r in report.stable_results
            src = join(get(sources, r.url, String[]), ", ")
            println(
                io,
                "| `",
                r.url,
                "` | ",
                _status_cell(r),
                " | ",
                r.outcome,
                " | ",
                r.attempts,
                " | `",
                src,
                "` |",
            )
        end

        println(io)
        println(io, "### `/stable/llms.txt` availability")
        println(io)
        println(io, "| URL | Status | Availability | Attempts |")
        println(io, "| :--- | :--- | :--- | ---: |")
        for r in report.llms_results
            avail = r.outcome == :ok ? "available" :
                (r.outcome == :transient ? "transient" : "not published")
            println(
                io,
                "| `",
                r.url,
                "` | ",
                _status_cell(r),
                " | ",
                avail,
                " | ",
                r.attempts,
                " |",
            )
        end
        return String(take!(io))
    end

    function _usage()::String
        return """
        Usage: julia dev/audit_epiaware_urls.jl [options]

        Options:
          --skill-dir <path>      Path to skills/epiaware-packages (default: repo path)
          --retries <int>         Attempts per URL on transient failures (default: 3)
          --retry-delay <float>   Base backoff delay in seconds (default: 2.0)
          --timeout <float>       Per-request timeout in seconds (default: 20.0)
          --allow-transient       Exit 0 with warning if only transient failures occur
          --require-llms          Fail when any /stable/llms.txt endpoint is missing
          --summary-file <path>   Append Markdown report to file (e.g. GITHUB_STEP_SUMMARY)
          -h, --help              Show this help message
        """
    end

    """
        parse_cli_args(args::AbstractVector{<:AbstractString}) -> CliOptions

    Parse command-line options for `dev/audit_epiaware_urls.jl`.
    """
    function parse_cli_args(args::AbstractVector{<:AbstractString})::CliOptions
        skill_dir = _default_skill_dir()
        retries = 3
        retry_delay = 2.0
        timeout = 20.0
        allow_transient = false
        require_llms = false
        summary_file::Union{Nothing, String} = nothing
        show_help = false

        i = 1
        n = length(args)
        while i <= n
            arg = String(args[i])
            if arg == "--help" || arg == "-h"
                show_help = true
                i += 1
            elseif arg == "--allow-transient"
                allow_transient = true
                i += 1
            elseif arg == "--require-llms"
                require_llms = true
                i += 1
            elseif arg in ("--skill-dir", "--retries", "--retry-delay", "--timeout", "--summary-file")
                i < n || throw(ArgumentError("Missing value for $arg"))
                val = String(args[i + 1])
                if arg == "--skill-dir"
                    skill_dir = val
                elseif arg == "--retries"
                    retries = parse(Int, val)
                elseif arg == "--retry-delay"
                    retry_delay = parse(Float64, val)
                elseif arg == "--timeout"
                    timeout = parse(Float64, val)
                elseif arg == "--summary-file"
                    summary_file = val
                end
                i += 2
            else
                throw(ArgumentError("Unknown option: $arg"))
            end
        end

        retries >= 1 || throw(ArgumentError("--retries must be >= 1, got $retries"))
        retry_delay >= 0 || throw(ArgumentError("--retry-delay must be >= 0, got $retry_delay"))
        timeout > 0 || throw(ArgumentError("--timeout must be > 0, got $timeout"))

        return CliOptions(
            skill_dir,
            retries,
            retry_delay,
            timeout,
            allow_transient,
            require_llms,
            summary_file,
            show_help,
        )
    end

    function main(args::AbstractVector{<:AbstractString} = copy(ARGS))::Int
        opts = parse_cli_args(args)
        if opts.show_help
            print(_usage())
            return 0
        end

        report = audit_epiaware_urls(
            opts.skill_dir;
            retries = opts.retries,
            retry_delay = opts.retry_delay,
            timeout = opts.timeout,
        )
        md = format_report(report; allow_transient = opts.allow_transient)
        print(md)

        if opts.summary_file !== nothing && !isempty(opts.summary_file)
            open(opts.summary_file, "a") do io
                write(io, md)
                write(io, "\n")
            end
        end

        if get(ENV, "GITHUB_ACTIONS", "") == "true"
            for r in report.stable_results
                if r.outcome == :transient
                    detail = r.error === nothing ? _status_cell(r) : r.error
                    println("::warning::Transient error auditing $(r.url): $detail")
                end
            end
        end

        return exit_code(
            report;
            allow_transient = opts.allow_transient,
            require_llms = opts.require_llms,
        )
    end

end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(EpiawareUrlAudit.main())
end
