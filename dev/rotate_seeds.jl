#!/usr/bin/env julia
# Maintainer script for rotating canonical fixture seeds on major releases.
# Usage:
#   julia --project=. dev/rotate_seeds.jl --salt 202700 [--skills a,b] [--dry-run]

module SeedRotation

    using EpiAwareSkills:
        EpiAwareSkills, FIXTURE_SCHEMA_VERSION, verify_sha256sums, write_sha256sums

    const JSON = EpiAwareSkills.JSON
    const sha256 = EpiAwareSkills.sha256

    struct FixtureSuiteSpec
        skill::String
        submodule::Symbol
        generator::Symbol
        verifier::Union{Nothing, Symbol}
    end

    const _KNOWN_SUITES = (
        FixtureSuiteSpec(
            "delay-distribution",
            :DelayDistributionFixtures,
            :generate_delay_fixtures,
            :verify_delay_fixtures,
        ),
        FixtureSuiteSpec(
            "rt-estimation",
            :RtEstimationFixtures,
            :generate_rt_fixtures,
            nothing,
        ),
        FixtureSuiteSpec(
            "nowcasting",
            :NowcastingFixtures,
            :generate_nowcasting_fixtures,
            nothing,
        ),
        FixtureSuiteSpec(
            "forecast-evaluation",
            :ForecastEvaluationFixtures,
            :generate_forecast_evaluation_fixtures,
            nothing,
        ),
        FixtureSuiteSpec(
            "epidemic-forecasting",
            :EpidemicForecastingFixtures,
            :generate_epidemic_forecasting_fixtures,
            nothing,
        ),
        FixtureSuiteSpec(
            "severity-estimation",
            :SeverityEstimationFixtures,
            :generate_severity_estimation_fixtures,
            :verify_severity_estimation_fixtures,
        ),
        FixtureSuiteSpec(
            "transmission-pairs",
            :TransmissionPairsFixtures,
            :generate_transmission_pairs_fixtures,
            nothing,
        ),
        FixtureSuiteSpec(
            "growth-rate-estimation",
            :GrowthRateEstimationFixtures,
            :generate_growth_rate_fixtures,
            nothing,
        ),
        FixtureSuiteSpec(
            "linelist-data-audit",
            :LinelistDataAuditFixtures,
            :generate_linelist_data_audit_fixtures,
            nothing,
        ),
    )

    """
        available_fixture_suites() -> Vector{FixtureSuiteSpec}

    Return the fixture generator suites currently defined inside `EpiAwareSkills`.
    """
    function available_fixture_suites()::Vector{FixtureSuiteSpec}
        found = FixtureSuiteSpec[]
        for spec in _KNOWN_SUITES
            isdefined(EpiAwareSkills, spec.submodule) || continue
            submod = getfield(EpiAwareSkills, spec.submodule)
            submod isa Module || continue
            isdefined(submod, spec.generator) || continue
            push!(found, spec)
        end
        return found
    end

    """
        update_skill_md_pin(skill_md_path::AbstractString, new_digest::AbstractString) -> Bool

    Update the 64-hex `SHA256SUMS` digest pin in `skill_md_path` to `new_digest`.
    Raises an error if `skill_md_path` does not contain a `SHA256SUMS` pin line
    with a 64-character lowercase hexadecimal digest.
    """
    function update_skill_md_pin(
            skill_md_path::AbstractString,
            new_digest::AbstractString,
        )::Bool
        digest = lowercase(String(strip(new_digest)))
        occursin(r"^[0-9a-f]{64}$", digest) || error("Invalid SHA-256 digest: $new_digest")
        text = read(skill_md_path, String)
        lines = split(text, '\n'; keepempty = true)
        replaced = false
        for i in eachindex(lines)
            if occursin("SHA256SUMS", lines[i]) && occursin(r"[0-9a-f]{64}", lines[i])
                lines[i] = replace(lines[i], r"[0-9a-f]{64}" => digest; count = 1)
                replaced = true
                break
            end
        end
        replaced || error("No SHA256SUMS 64-hex digest pin found in $skill_md_path")
        write(skill_md_path, join(lines, '\n'))
        return true
    end

    function _invoke_generator(fn::Function, fixtures_dir::AbstractString, salt::Int)
        ms = methods(fn)
        has_salt = any(m -> :seed_salt in Base.kwarg_decl(m), ms)
        has_seed = any(m -> :seed in Base.kwarg_decl(m), ms)
        if has_salt
            return fn(fixtures_dir; seed_salt = salt)
        elseif has_seed && salt != 0
            return fn(fixtures_dir; seed = 2026 + salt)
        else
            return fn(fixtures_dir)
        end
    end

    function _verify_schema_and_controls(fixtures_dir::AbstractString)::Vector{String}
        errors = String[]
        manifest_path = joinpath(fixtures_dir, "data", "manifest.json")
        if !isfile(manifest_path)
            push!(errors, "Missing data/manifest.json in $fixtures_dir")
        else
            manifest = JSON.parse(read(manifest_path, String))
            if get(manifest, "fixture_schema_version", nothing) != FIXTURE_SCHEMA_VERSION
                push!(
                    errors,
                    "Invalid fixture_schema_version in $manifest_path",
                )
            end
        end

        for tier in ("tier1", "tier2")
            tdir = joinpath(fixtures_dir, "reference", tier)
            isdir(tdir) || continue
            for fname in sort(readdir(tdir))
                endswith(fname, ".json") || continue
                path = joinpath(tdir, fname)
                obj = JSON.parse(read(path, String))
                if get(obj, "fixture_schema_version", nothing) != FIXTURE_SCHEMA_VERSION
                    push!(errors, "Invalid fixture_schema_version in $path")
                end
                if tier == "tier2"
                    has_ctrl = haskey(obj, "negative_controls") ||
                        haskey(obj, "invariants") ||
                        haskey(obj, "conversions") ||
                        (
                        haskey(obj, "calibration") &&
                            obj["calibration"] isa AbstractDict &&
                            haskey(obj["calibration"], "negative_controls")
                    )
                    if !has_ctrl
                        push!(errors, "Missing negative controls or invariants in $path")
                    end
                end
            end
        end
        return errors
    end

    function _rotate_one_suite(
            spec::FixtureSuiteSpec,
            salt::Int,
            root::AbstractString;
            dry_run::Bool,
            skip_verify::Bool,
        )
        src_skill_dir = joinpath(root, "skills", spec.skill)
        isdir(src_skill_dir) || error("Skill directory not found: $src_skill_dir")

        work_skill_dir = if dry_run
            tmp = mktempdir()
            dst = joinpath(tmp, spec.skill)
            cp(src_skill_dir, dst)
            dst
        else
            src_skill_dir
        end

        try
            fixtures_dir = joinpath(work_skill_dir, "assets", "fixtures")
            skill_md = joinpath(work_skill_dir, "SKILL.md")
            submod = getfield(EpiAwareSkills, spec.submodule)
            gen_fn = getfield(submod, spec.generator)

            _invoke_generator(gen_fn, fixtures_dir, salt)
            sums_path = write_sha256sums(fixtures_dir)
            sum_errors = verify_sha256sums(sums_path)
            isempty(sum_errors) || error("SHA256SUMS verification failed: $(join(sum_errors, "; "))")

            schema_errors = skip_verify ? String[] : _verify_schema_and_controls(fixtures_dir)
            isempty(schema_errors) ||
                error("Schema verification failed for $(spec.skill): $(join(schema_errors, "; "))")

            if !skip_verify && spec.verifier !== nothing && isdefined(submod, spec.verifier)
                ver_fn = getfield(submod, spec.verifier)
                res = ver_fn(fixtures_dir)
                if res isa AbstractVector && !isempty(res)
                    error("Suite verifier failed for $(spec.skill): $(join(res, "; "))")
                elseif res === false
                    error("Suite verifier returned false for $(spec.skill)")
                end
            end

            new_digest = bytes2hex(sha256(read(sums_path)))
            pin_updated = update_skill_md_pin(skill_md, new_digest)

            return (
                skill = spec.skill,
                salt = salt,
                dry_run = dry_run,
                sha256sums_ok = isempty(sum_errors),
                schema_ok = isempty(schema_errors),
                pin_updated = pin_updated,
                new_digest = new_digest,
            )
        finally
            if dry_run
                rm(dirname(work_skill_dir); recursive = true, force = true)
            end
        end
    end

    """
        rotate_seeds(; salt, root = pkgdir(EpiAwareSkills), skills = nothing, dry_run = false, skip_verify = false)

    Regenerate fixture suites with `seed_salt = salt`, refresh every `SHA256SUMS`,
    verify schema version and controls, and update pinned digests in each `SKILL.md`.
    """
    function rotate_seeds(;
            salt::Int,
            root::AbstractString = something(pkgdir(EpiAwareSkills), pwd()),
            skills::Union{Nothing, Vector{String}} = nothing,
            dry_run::Bool = false,
            skip_verify::Bool = false,
        )
        available = available_fixture_suites()
        selected = if skills === nothing
            available
        else
            want = Set(skills)
            matched = FixtureSuiteSpec[s for s in available if s.skill in want]
            found_names = Set(s.skill for s in matched)
            missing_names = sort(collect(setdiff(want, found_names)))
            isempty(missing_names) ||
                error("Unknown or unavailable fixture suites: $(join(missing_names, ", "))")
            matched
        end

        return [
            _rotate_one_suite(
                spec,
                salt,
                root;
                dry_run = dry_run,
                skip_verify = skip_verify,
            ) for spec in selected
        ]
    end

    """
        parse_cli_args(args::AbstractVector{<:AbstractString}) -> NamedTuple

    Parse command-line arguments for `dev/rotate_seeds.jl`.
    """
    function parse_cli_args(args::AbstractVector{<:AbstractString})
        salt = nothing
        root = nothing
        skills = nothing
        dry_run = false
        skip_verify = false
        show_help = false

        i = 1
        while i <= length(args)
            arg = String(args[i])
            if arg == "--salt"
                i < length(args) || error("--salt requires an integer value")
                i += 1
                salt = parse(Int, args[i])
            elseif arg == "--skills"
                i < length(args) || error("--skills requires a comma-separated list")
                i += 1
                skills = String[String(strip(s)) for s in split(args[i], ',') if !isempty(strip(s))]
            elseif arg == "--root"
                i < length(args) || error("--root requires a directory path")
                i += 1
                root = String(args[i])
            elseif arg == "--dry-run"
                dry_run = true
            elseif arg == "--skip-verify"
                skip_verify = true
            elseif arg == "--help" || arg == "-h"
                show_help = true
            else
                error("Unknown option: $arg")
            end
            i += 1
        end

        if !show_help && salt === nothing
            error("Missing required argument --salt <Int>")
        end

        return (
            salt = salt,
            root = root,
            skills = skills,
            dry_run = dry_run,
            skip_verify = skip_verify,
            show_help = show_help,
        )
    end

    function main(args::AbstractVector{<:AbstractString} = ARGS)::Int
        opts = parse_cli_args(args)
        if opts.show_help
            println("Usage: julia --project=. dev/rotate_seeds.jl --salt <Int> [--skills a,b] [--root <dir>] [--dry-run]")
            return 0
        end
        root = opts.root === nothing ? something(pkgdir(EpiAwareSkills), pwd()) : opts.root
        report = rotate_seeds(;
            salt = something(opts.salt),
            root = root,
            skills = opts.skills,
            dry_run = opts.dry_run,
            skip_verify = opts.skip_verify,
        )
        for row in report
            mode = row.dry_run ? "dry-run" : "updated"
            println("[$mode] $(row.skill) salt=$(row.salt) digest=$(row.new_digest)")
        end
        return 0
    end

end # module SeedRotation

if abspath(PROGRAM_FILE) == @__FILE__
    exit(SeedRotation.main(ARGS))
end
