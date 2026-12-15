@testmodule SkillTestHelpers begin
    using EpiAwareSkills: EpiAwareSkills, sync_skill_manifests,
        verify_sha256sums
    using Test: @test

    const JSON = EpiAwareSkills.JSON

    function json_approx_equal(
            a,
            b;
            rtol::Float64 = 1.0e-5,
            atol::Float64 = 1.0e-6,
        )::Bool
        if a isa AbstractDict && b isa AbstractDict
            Set(string.(keys(a))) == Set(string.(keys(b))) || return false
            return all(
                k -> json_approx_equal(
                    a[k],
                    b[string(k)];
                    rtol = rtol,
                    atol = atol,
                ),
                keys(a),
            )
        elseif a isa AbstractVector && b isa AbstractVector
            length(a) == length(b) || return false
            return all(
                i -> json_approx_equal(a[i], b[i]; rtol = rtol, atol = atol),
                eachindex(a),
            )
        elseif a isa Bool || b isa Bool
            return a === b
        elseif a isa Integer && b isa Integer
            return a == b
        elseif a isa Real && b isa Real
            return isapprox(Float64(a), Float64(b); rtol = rtol, atol = atol)
        end
        return a == b
    end

    function manifest_paths(sums_file::AbstractString)::Vector{String}
        return sort!(
            String[
                strip(split(strip(line); limit = 2)[2]) for
                    line in eachline(sums_file) if !isempty(strip(line))
            ],
        )
    end

    function assert_fixture_parity(
            suite::Module,
            fixtures_dir::AbstractString;
            rtol::Float64 = 1.0e-5,
            atol::Float64 = 1.0e-6,
            json_comparator = nothing,
        )
        sums_path = joinpath(fixtures_dir, "SHA256SUMS")
        @test isfile(sums_path)
        @test isempty(verify_sha256sums(sums_path))

        return mktempdir() do tmp
            gen_files = suite.generate(tmp)
            @test !isempty(gen_files)
            @test endswith(last(gen_files), "SHA256SUMS")

            gen_sums = joinpath(tmp, "SHA256SUMS")
            @test isfile(gen_sums)
            @test isempty(verify_sha256sums(gen_sums))

            committed_paths = filter(!=("README.md"), manifest_paths(sums_path))
            regen_paths = filter(!=("README.md"), manifest_paths(gen_sums))
            @test regen_paths == committed_paths

            for rel in committed_paths
                p_ref = joinpath(fixtures_dir, split(rel, '/')...)
                p_gen = joinpath(tmp, split(rel, '/')...)
                @test isfile(p_ref)
                @test isfile(p_gen)
                if endswith(rel, ".json")
                    j_ref = JSON.parse(read(p_ref, String))
                    j_gen = JSON.parse(read(p_gen, String))
                    ok = if json_comparator === nothing
                        json_approx_equal(
                            j_ref,
                            j_gen;
                            rtol = rtol,
                            atol = atol,
                        )
                    else
                        json_comparator(rel, j_ref, j_gen)
                    end
                    @test ok
                else
                    @test read(p_ref) == read(p_gen)
                end
            end
            return gen_files
        end
    end

    function assert_no_truth_leaks(
            skill_dir::AbstractString,
            tokens::AbstractVector{<:AbstractString};
            word_boundary::Bool = false,
            include_tier1::Bool = false,
        )
        for (dir, _, files) in walkdir(skill_dir)
            for fname in sort(files)
                path = joinpath(dir, fname)
                rel = replace(relpath(path, skill_dir), '\\' => '/')
                startswith(rel, "assets/fixtures/reference/tier2/") && continue
                endswith(rel, ".csv") && continue
                endswith(rel, "SHA256SUMS") && continue
                is_visible_json = rel == "assets/fixtures/data/manifest.json" ||
                    (
                    include_tier1 &&
                        startswith(rel, "assets/fixtures/reference/tier1/") &&
                        endswith(rel, ".json")
                )
                (endswith(rel, ".md") || is_visible_json) || continue
                content = read(path, String)
                for tok in tokens
                    if word_boundary
                        pat = replace(String(tok), "." => "\\.")
                        rx = Regex("(?<![0-9.])" * pat * "(?![0-9])")
                        @test !occursin(rx, content)
                    else
                        @test !occursin(tok, content)
                    end
                end
            end
        end
        return nothing
    end

    function make_minimal_repo(
            dir::AbstractString;
            version::AbstractString = "0.1.0",
            project_toml::Union{Nothing, AbstractString} = nothing,
            plugin_json::Union{Nothing, AbstractString} = nothing,
            agents_skills_json::AbstractString =
                "{\"entries\":[{\"path\":\"skills\"}]}\n",
            marketplace_json::Union{Nothing, AbstractString} = nothing,
            skill_name::Union{Nothing, AbstractString} = nothing,
            skill_md::Union{Nothing, AbstractString} = nothing,
            with_logo::Bool = false,
            sync_manifests::Bool = false,
        )
        if with_logo
            mkpath(joinpath(dir, "docs", "src", "assets"))
            write(
                joinpath(dir, "docs", "src", "assets", "logo.svg"),
                "<svg/>\n",
            )
        end
        write(
            joinpath(dir, "Project.toml"),
            project_toml === nothing ?
                "name = \"Demo\"\nversion = \"$version\"\n" : project_toml,
        )
        write(
            joinpath(dir, "plugin.json"),
            plugin_json === nothing ?
                "{\"name\":\"epiaware-skills\"," *
                "\"version\":\"$version\"}\n" : plugin_json,
        )
        mkpath(joinpath(dir, ".agents"))
        write(joinpath(dir, ".agents", "skills.json"), agents_skills_json)
        mkpath(joinpath(dir, ".claude-plugin"))
        if skill_name !== nothing
            sdir = joinpath(dir, "skills", skill_name)
            mkpath(sdir)
            default_md = """
            ---
            name: $skill_name
            description: Minimal test skill for repository checks.
            license: MIT
            ---

            # $skill_name

            Minimal skill body.
            """
            write(
                joinpath(sdir, "SKILL.md"),
                skill_md === nothing ? default_md : skill_md,
            )
        end
        if sync_manifests
            sync_skill_manifests(dir)
        elseif marketplace_json !== nothing
            write(
                joinpath(dir, ".claude-plugin", "marketplace.json"),
                marketplace_json,
            )
        else
            write(
                joinpath(dir, ".claude-plugin", "marketplace.json"),
                "{\"name\":\"demo\",\"version\":\"$version\",\"plugins\":[]}\n",
            )
        end
        return nothing
    end
end
