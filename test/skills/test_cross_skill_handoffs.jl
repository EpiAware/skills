@testitem "cross-skill handoff contracts across modelling skills" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    const JSON = EpiAwareSkills.JSON
    root = pkgdir(EpiAwareSkills)
    skills_dir = joinpath(root, "skills")

    modelling_skills = (
        "linelist-data-audit",
        "delay-distribution",
        "transmission-pairs",
        "nowcasting",
        "growth-rate-estimation",
        "rt-estimation",
        "severity-estimation",
        "epidemic-forecasting",
        "forecast-evaluation",
    )

    read_skill(skill, parts...) = read(
        joinpath(skills_dir, skill, parts...),
        String
    )
    to_posix(path) = replace(normpath(abspath(path)), '\\' => '/')

    function parse_decimal_grid(text::AbstractString)::Vector{Float64}
        m = match(r"`(0\.\d+(?:\s*,\s*0\.\d+)+)`", text)
        m === nothing && return Float64[]
        return [parse(Float64, strip(tok)) for tok in split(m.captures[1], ',')]
    end

    function parse_percent_grid(text::AbstractString)::Vector{Float64}
        m = match(r"`(\d+(?:\.\d+)?%(?:\s*,\s*\d+(?:\.\d+)?%)+)`", text)
        m === nothing && return Float64[]
        return [
            parse(Float64, strip(tok, [' ', '%'])) / 100.0 for
                tok in split(m.captures[1], ',')
        ]
    end

    function parse_rt_quantile_columns(text::AbstractString)::Vector{Float64}
        m = match(r"`(day_or_date,[^`]+)`", text)
        m === nothing && return Float64[]
        levels = Float64[]
        for col in split(m.captures[1], ',')
            qm = match(r"^rt_q(\d+)$", strip(col))
            qm === nothing && continue
            push!(levels, parse(Float64, "0." * String(qm.captures[1])))
        end
        return levels
    end

    function extract_markdown_link_targets(text::AbstractString)::Vector{String}
        targets = String[]
        in_fence = false
        for line in split(text, '\n')
            if startswith(lstrip(line), "```")
                in_fence = !in_fence
                continue
            end
            in_fence && continue
            for m in eachmatch(r"\[[^\]]+\]\(([^)]+)\)", line)
                push!(targets, String(strip(m.captures[1])))
            end
        end
        return targets
    end

    @testset "Shared quantile grid conventions across modelling skills" begin
        shared_grid = [0.01, 0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99]
        charniga_grid = [0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99]
        core_5_grid = [0.05, 0.25, 0.5, 0.75, 0.95]

        @test issorted(shared_grid; lt = <)
        @test isapprox(
            shared_grid .+ reverse(shared_grid),
            ones(length(shared_grid));
            atol = 1.0e-12,
        )

        # nowcasting and rt-estimation share the exact 9-point grid
        # (0.01..0.99).
        nowcast_handoff = read_skill(
            "nowcasting",
            "references",
            "handoff-contracts.md"
        )
        nowcast_stage5 = read_skill(
            "nowcasting",
            "references",
            "05-report-and-handoff.md"
        )
        @test parse_decimal_grid(nowcast_handoff) == shared_grid
        @test parse_decimal_grid(nowcast_stage5) == shared_grid

        rt_handoff = read_skill(
            "rt-estimation",
            "references",
            "delay-handoff-contract.md"
        )
        rt_stage5 = read_skill(
            "rt-estimation",
            "references",
            "05-report-and-handoff.md"
        )
        @test parse_rt_quantile_columns(rt_handoff) == shared_grid
        @test parse_rt_quantile_columns(rt_stage5) == shared_grid
        @test occursin(
            "q01 <= q025 <= q05 <= q25 <= q50 <= q75 <= q95 <= q975 <= q99",
            rt_stage5,
        )

        # delay-distribution reports the Charniga 8-point grid (2.5%..99%), a
        # subset of the shared 9-point grid and superset of the core 5-quantile
        # grid.
        delay_stage5 = read_skill(
            "delay-distribution", "references", "05-report-and-handoff.md"
        )
        delay_checklist = read_skill(
            "delay-distribution", "references", "charniga-checklist.md"
        )
        delay_grid_s5 = parse_percent_grid(delay_stage5)
        delay_grid_cl = parse_percent_grid(delay_checklist)
        @test delay_grid_s5 == charniga_grid
        @test delay_grid_cl == charniga_grid
        @test all(q -> q in shared_grid, delay_grid_s5)
        @test all(q -> q in delay_grid_s5, core_5_grid)

        # epidemic-forecasting uses the exact 9-point shared grid, and
        # transmission-pairs uses the 8-point Charniga grid.
        ef_stage5 = read_skill(
            "epidemic-forecasting",
            "references",
            "05-report-and-handoff.md"
        )
        @test parse_decimal_grid(ef_stage5) == shared_grid

        tp_stage5 = read_skill(
            "transmission-pairs",
            "references",
            "05-report-and-handoff.md"
        )
        @test parse_decimal_grid(tp_stage5) == charniga_grid

        # forecast-evaluation E2 fixture uses the symmetric 5-quantile subset of
        # every upstream skill's grid, and scoring-guide aligns 50% and 90%
        # intervals.
        fe_manifest = JSON.parse(
            read_skill(
                "forecast-evaluation",
                "assets",
                "fixtures",
                "data",
                "manifest.json"
            )
        )
        e2_entries = filter(f -> f["id"] == "E2", fe_manifest["fixtures"])
        @test length(e2_entries) == 1
        fe_grid = Float64.(e2_entries[1]["quantile_levels"])
        @test fe_grid == core_5_grid
        @test isapprox(
            fe_grid .+ reverse(fe_grid),
            ones(length(fe_grid));
            atol = 1.0e-12
        )
        @test all(q -> q in shared_grid, fe_grid)
        @test all(q -> q in delay_grid_s5, fe_grid)

        scoring_guide = read_skill(
            "forecast-evaluation",
            "references",
            "scoring-guide.md"
        )
        @test occursin("[0.25, 0.75]", scoring_guide)
        @test occursin("[0.05, 0.95]", scoring_guide)
        @test occursin("q_0.5", scoring_guide)
    end

    @testset "0-indexed observation delay vs 1-indexed generation interval PMFs" begin
        delay_handoff = read_skill(
            "delay-distribution", "references", "downstream-handoff.md"
        )
        rt_handoff = read_skill(
            "rt-estimation",
            "references",
            "delay-handoff-contract.md"
        )
        nowcast_handoff = read_skill(
            "nowcasting",
            "references",
            "handoff-contracts.md"
        )

        # Producer (delay-distribution) distinguishes 0-indexed observation
        # delays from 1-indexed generation-time PMFs with zero mass at day 0.
        @test occursin("0_indexed_observation_pmf", delay_handoff)
        @test occursin("0, 1, ..., D", delay_handoff)
        @test occursin("1_indexed_generation_time_pmf", delay_handoff)
        @test occursin("1, 2, ..., D", delay_handoff)
        @test occursin("p[0] = 0", delay_handoff)
        @test occursin(
            r"left-truncate at lag 1 and renormalise"i,
            delay_handoff
        )
        @test occursin("completeness_cdf", delay_handoff)
        @test occursin("F(D) = 1.0", delay_handoff)
        @test occursin("source_gi_note", delay_handoff)
        @test occursin("nowcasting_double_counting_warning", delay_handoff)

        # Consumer (rt-estimation) aligns with both PMF indexing conventions and
        # left-truncation default.
        @test occursin("obs_delay_pmf_lag0", rt_handoff)
        @test occursin("0..L_w-1", rt_handoff)
        @test occursin("gi_pmf_lag1", rt_handoff)
        @test occursin("1..L", rt_handoff)
        @test occursin("g_0 = 0", rt_handoff)
        @test occursin(r"left-truncate at lag 1 and renormalise"i, rt_handoff)
        @test occursin("gi_source", rt_handoff)
        @test occursin("SI_proxy_with_variance_caveat", rt_handoff)
        @test occursin("truncation_pmf_lag0", rt_handoff)
        @test occursin("truncation_cdf_lag0", rt_handoff)

        # Consumer (nowcasting) requires 0-indexed delay masses (0..D, D+1
        # classes) and warns against double-counting linelist and triangle data.
        @test occursin("0-indexed", nowcast_handoff)
        @test occursin("d = 0, 1, ..., D", nowcast_handoff)
        @test occursin("D + 1", nowcast_handoff)
        @test occursin(r"double-counting"i, nowcast_handoff)

        # Committed fixture manifests uphold the same PMF indexing invariants.
        rt_manifest = JSON.parse(
            read_skill(
                "rt-estimation",
                "assets",
                "fixtures",
                "data",
                "manifest.json"
            )
        )
        @test occursin("g_0 = 0", rt_manifest["conventions"]["gi_pmf_lag1"])
        @test occursin(
            "0..L_w-1",
            rt_manifest["conventions"]["obs_delay_pmf_lag0"]
        )
        for entry in rt_manifest["fixtures"]
            gi = Float64.(entry["gi_pmf_lag1"])
            w = Float64.(entry["obs_delay_pmf_lag0"])
            @test isapprox(sum(gi), 1.0; atol = 1.0e-5)
            @test isapprox(sum(w), 1.0; atol = 1.0e-5)
            @test first(w) > 0.0
            if entry["right_truncated"]
                tpmf = Float64.(entry["truncation_pmf_lag0"])
                tcdf = Float64.(entry["truncation_cdf_lag0"])
                @test length(tpmf) == entry["truncation_max_lag"] + 1
                @test length(tcdf) == length(tpmf)
                @test isapprox(tcdf, cumsum(tpmf); atol = 1.0e-5)
                @test isapprox(last(tcdf), 1.0; atol = 1.0e-8)
            end
        end

        nc_manifest = JSON.parse(
            read_skill(
                "nowcasting",
                "assets",
                "fixtures",
                "data",
                "manifest.json"
            )
        )
        @test occursin(
            "0-indexed",
            nc_manifest["conventions"]["delay_indexing"]
        )
        @test occursin("D+1", nc_manifest["conventions"]["delay_indexing"])
    end

    @testset "Three-route nowcasting -> rt-estimation and forecast-evaluation handoffs" begin
        nowcast_handoff = read_skill(
            "nowcasting",
            "references",
            "handoff-contracts.md"
        )
        nowcast_stage5 = read_skill(
            "nowcasting",
            "references",
            "05-report-and-handoff.md"
        )
        rt_handoff = read_skill(
            "rt-estimation",
            "references",
            "delay-handoff-contract.md"
        )

        # Both skills document all three valid handoff routes and forbid median
        # plug-in and double-correction.
        for text in (nowcast_handoff, rt_handoff)
            @test occursin(r"joint.*model"i, text)
            @test occursin(r"completeness.*likelihood"i, text)
            @test occursin("R2", text)
            @test occursin(r"refit or importance-weight"i, text)
            @test occursin(r"never.*nowcast median"i, text)
            @test occursin(r"overconfiden"i, text)
            @test occursin(r"double-correct"i, text)
        end

        # Producer export schema in nowcasting Stage 5 matches
        # handoff-contracts.md.
        @test occursin("draw_id,reference_date,count", nowcast_handoff)
        @test occursin("draw_id, reference_date, count", nowcast_stage5)
        @test occursin(r"never pass only the nowcast median"i, nowcast_stage5)

        # Downstream handoffs into forecast-evaluation align on joint draw
        # trajectories, model-independent truth, and upstream feedback loops.
        fe_stage1 = read_skill(
            "forecast-evaluation",
            "references",
            "01-scope-and-audit.md"
        )
        fe_stage5 = read_skill(
            "forecast-evaluation", "references", "05-report-and-handoff.md"
        )
        @test occursin(
            "origin_date, reference_date, horizon, draw_id, value",
            nowcast_handoff
        )
        @test occursin("model-independent truth", nowcast_handoff)
        @test occursin("truth_delay", nowcast_handoff)

        @test occursin("predicted_cases_draws.csv", rt_handoff)
        @test occursin("draw_id,day_or_date,predicted_cases", rt_handoff)
        @test occursin(r"energy and variogram"i, rt_handoff)

        @test occursin("model-independent", fe_stage1)
        @test occursin("truth_delay", fe_stage1)
        @test occursin("data_vintage_used <= origin_date", fe_stage1)
        @test occursin("`rt-estimation`", fe_stage5)
        @test occursin("`nowcasting`", fe_stage5)
    end

    @testset "Cross-skill references and in-skill relative link containment" begin
        github_skill_re = r"^https://github\.com/EpiAware/skills/tree/main/skills/([a-z0-9-]+)(?:/.*)?$"

        skill_corpus = Dict{String, String}()

        for skill in modelling_skills
            sdir = joinpath(skills_dir, skill)
            norm_skill = rstrip(to_posix(sdir), '/')
            chunks = String[]

            for (dir, _, files) in walkdir(sdir)
                for fname in sort(files)
                    endswith(fname, ".md") || continue
                    path = joinpath(dir, fname)
                    text = read(path, String)
                    push!(chunks, text)

                    for raw in extract_markdown_link_targets(text)
                        isempty(raw) && continue
                        if startswith(raw, "https://github.com/EpiAware/skills/")
                            m = match(github_skill_re, raw)
                            if m !== nothing
                                target_skill = String(m.captures[1])
                                @test isfile(
                                    joinpath(
                                        skills_dir,
                                        target_skill,
                                        "SKILL.md"
                                    )
                                )
                            end
                            continue
                        end
                        (
                            startswith(raw, "http://") ||
                                startswith(raw, "https://") ||
                                startswith(raw, "mailto:") ||
                                startswith(raw, "#") ||
                                startswith(raw, "file://") ||
                                startswith(raw, "@")
                        ) && continue

                        rel_target = first(split(raw, '#'))
                        isempty(rel_target) && continue
                        abs_target = normpath(
                            abspath(joinpath(dirname(path), rel_target))
                        )
                        resolved = replace(abs_target, '\\' => '/')
                        @test ispath(abs_target)
                        @test resolved == norm_skill ||
                            startswith(resolved, norm_skill * "/")
                    end
                end
            end

            skill_corpus[skill] = join(chunks, "\n")
            @test occursin("`epiaware-packages`", skill_corpus[skill])
        end

        # Verify the expected end-to-end reference graph across all 9 domain
        # skills.
        expected_edges = (
            "linelist-data-audit" => (
                "delay-distribution",
                "nowcasting",
                "rt-estimation",
            ),
            "delay-distribution" => (
                "linelist-data-audit",
                "transmission-pairs",
                "rt-estimation",
                "nowcasting",
                "severity-estimation",
            ),
            "transmission-pairs" => ("rt-estimation", "growth-rate-estimation"),
            "nowcasting" => (
                "linelist-data-audit",
                "delay-distribution",
                "rt-estimation",
                "forecast-evaluation",
            ),
            "growth-rate-estimation" => (
                "nowcasting",
                "transmission-pairs",
                "delay-distribution",
                "rt-estimation",
                "forecast-evaluation",
            ),
            "rt-estimation" => (
                "transmission-pairs",
                "delay-distribution",
                "nowcasting",
                "growth-rate-estimation",
                "epidemic-forecasting",
                "forecast-evaluation",
            ),
            "severity-estimation" => ("delay-distribution",),
            "epidemic-forecasting" => (
                "nowcasting",
                "delay-distribution",
                "rt-estimation",
                "forecast-evaluation",
            ),
            "forecast-evaluation" => (
                "epidemic-forecasting",
                "rt-estimation",
                "growth-rate-estimation",
                "nowcasting",
            ),
        )
        for (src, targets) in expected_edges
            for dst in targets
                @test occursin(
                    Regex("(`$dst`|/skills/$dst\\b)"),
                    skill_corpus[src]
                )
            end
        end
    end
end
