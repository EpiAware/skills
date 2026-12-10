using JSON: JSON

function format_matrix_markdown(results::AbstractVector)
    lines = String[
        "| Language | Domain | Fixture | Kind | Status | Detail |",
        "| :--- | :--- | :--- | :--- | :---: | :--- |",
    ]
    for r in results
        status = r["passed"] === true ? "PASS" : "FAIL"
        push!(
            lines,
            "| $(r["language"]) | $(r["domain"]) | `$(r["fixture"])` | $(r["kind"]) | $(status) | $(r["detail"]) |",
        )
    end
    return join(lines, '\n') * "\n"
end

function _run_json_command(cmd::Cmd)
    output = read(ignorestatus(cmd), String)
    return JSON.parse(output)
end

function run_cross_language_matrix(
        root::AbstractString;
        languages::Vector{String} = ["julia", "r", "stan"],
    )
    xl_dir = joinpath(root, "dev", "cross_language")
    all_results = Vector{Dict{String, Any}}()

    if "julia" in languages
        mod = Module(:CrossLanguageJuliaRun)
        Base.include(mod, joinpath(xl_dir, "julia", "verify_julia_fixtures.jl"))
        fn = Base.invokelatest(getfield, mod, :run_julia_suite)
        append!(all_results, Base.invokelatest(fn, root))
    end

    if "r" in languages
        for script in (
                "verify_delay_distribution.R",
                "verify_rt_estimation.R",
                "verify_nowcasting.R",
                "verify_forecast_evaluation.R",
            )
            path = joinpath(xl_dir, "r", script)
            append!(all_results, _run_json_command(`Rscript $path $root`))
        end
    end

    if "stan" in languages
        path = joinpath(xl_dir, "stan", "verify_stan_fixtures.R")
        append!(all_results, _run_json_command(`Rscript $path $root`))
    end

    return all_results
end

function _parse_languages(args::Vector{String})
    for a in args
        if startswith(a, "--only=")
            return String.(split(a[8:end], ','))
        end
    end
    return ["julia", "r", "stan"]
end

if abspath(PROGRAM_FILE) == @__FILE__
    root = normpath(joinpath(@__DIR__, "..", ".."))
    langs = _parse_languages(ARGS)
    results = run_cross_language_matrix(root; languages = langs)
    println(format_matrix_markdown(results))
    n_pass = count(r -> r["passed"] === true, results)
    n_tot = length(results)
    println("Summary: $n_pass / $n_tot checks passed.")
    n_pass == n_tot || exit(1)
end
