@testitem "Evals schema, stratification, unseen isolation, and prose hygiene" tags = [:evals] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    evals_dir = joinpath(root, "evals")
    readme_path = joinpath(evals_dir, "README.md")
    triggers_path = joinpath(evals_dir, "triggers.json")
    tasks_path = joinpath(evals_dir, "tasks.json")

    skills_dir = joinpath(root, "skills")
    expected_skills = sort(
        [
            d for d in readdir(skills_dir) if
                !startswith(d, ".") && isfile(
                    joinpath(skills_dir, d, "SKILL.md")
                )
        ]
    )
    expected_skill_set = Set(expected_skills)
    @test length(expected_skills) == 13
    expected_task_skill_set = Set(
        [
            "delay-distribution",
            "rt-estimation",
            "nowcasting",
            "forecast-evaluation",
            "julia-workflow",
        ]
    )

    function is_windows_safe_relpath(p::AbstractString)::Bool
        isempty(p) && return false
        occursin('\\', p) && return false
        startswith(p, "/") && return false
        occursin(r"^[A-Za-z]:", p) && return false
        parts = split(p, '/')
        return !any(seg -> isempty(seg) || seg == "." || seg == "..", parts)
    end

    @testset "Directory presence, zero Python files, and Windows-safe layout" begin
        @test isdir(evals_dir)
        @test isfile(readme_path)
        @test isfile(triggers_path)
        @test isfile(tasks_path)

        for (dir, dirs, files) in walkdir(evals_dir)
            sort!(dirs)
            for f in sort(files)
                lower_f = lowercase(f)
                @test !endswith(lower_f, ".py")
                @test f != "mcp_config.json"
                @test f != ".mcp.json"
                rel = replace(relpath(joinpath(dir, f), evals_dir), '\\' => '/')
                @test is_windows_safe_relpath(rel)
            end
        end
    end

    @testset "evals/triggers.json schema, 60/40 split, and skill balance" begin
        triggers = EpiAwareSkills.JSON.parse(read(triggers_path, String))
        @test triggers isa AbstractDict

        for key in (
                "schema_version",
                "description",
                "target_skills",
                "split_policy",
                "cases",
            )
            @test haskey(triggers, key)
        end

        target_skills = String[string(s) for s in triggers["target_skills"]]
        @test Set(target_skills) == expected_skill_set
        @test length(target_skills) == length(expected_skills)
        for skill in target_skills
            @test isfile(joinpath(root, "skills", skill, "SKILL.md"))
        end

        policy = triggers["split_policy"]
        @test policy isa AbstractDict
        @test isapprox(Float64(policy["dev_fraction"]), 0.6; atol = 1.0e-9)
        @test isapprox(Float64(policy["test_fraction"]), 0.4; atol = 1.0e-9)
        @test !isempty(strip(string(policy["holdout_rule"])))

        cases = triggers["cases"]
        @test cases isa AbstractVector
        @test !isempty(cases)

        seen_ids = Set{String}()
        seen_prompts = Set{String}()
        counts = Dict{Tuple{String, String, Bool}, Int}()

        for c in cases
            @test c isa AbstractDict
            for key in (
                    "id",
                    "skill",
                    "partition",
                    "should_trigger",
                    "category",
                    "prompt",
                    "expected_alternative",
                    "rationale",
                )
                @test haskey(c, key)
            end

            cid = string(c["id"])
            @test !isempty(cid)
            @test !(cid in seen_ids)
            push!(seen_ids, cid)

            skill = string(c["skill"])
            @test skill in expected_skill_set

            part = string(c["partition"])
            @test part in ("dev", "test")

            st = c["should_trigger"]
            @test st isa Bool

            prompt = strip(string(c["prompt"]))
            @test !isempty(prompt)
            norm_prompt = lowercase(prompt)
            @test !(norm_prompt in seen_prompts)
            push!(seen_prompts, norm_prompt)

            @test !isempty(strip(string(c["category"])))
            @test !isempty(strip(string(c["rationale"])))

            alt = c["expected_alternative"]
            if st
                @test alt === nothing
            else
                @test alt isa AbstractString
                alt_str = strip(alt)
                @test !isempty(alt_str)
                @test alt_str != skill
                @test alt_str == "none" ||
                    isfile(joinpath(root, "skills", alt_str, "SKILL.md"))
            end

            k = (skill, part, st)
            counts[k] = get(counts, k, 0) + 1
        end

        n_total = length(cases)
        n_dev = count(c -> string(c["partition"]) == "dev", cases)
        n_test = count(c -> string(c["partition"]) == "test", cases)
        n_pos = count(c -> c["should_trigger"] === true, cases)
        n_neg = count(c -> c["should_trigger"] === false, cases)

        @test n_dev + n_test == n_total
        @test isapprox(n_dev / n_total, 0.6; atol = 1.0e-9)
        @test isapprox(n_test / n_total, 0.4; atol = 1.0e-9)
        @test n_pos == n_neg

        # Stratified 60/40 split and exact pos/neg balance for every skill.
        for skill in expected_skills
            dev_pos = get(counts, (skill, "dev", true), 0)
            dev_neg = get(counts, (skill, "dev", false), 0)
            test_pos = get(counts, (skill, "test", true), 0)
            test_neg = get(counts, (skill, "test", false), 0)

            skill_dev = dev_pos + dev_neg
            skill_test = test_pos + test_neg
            skill_total = skill_dev + skill_test

            @test dev_pos >= 2
            @test dev_neg >= 2
            @test test_pos >= 2
            @test test_neg >= 2
            @test dev_pos == dev_neg
            @test test_pos == test_neg
            @test isapprox(skill_dev / skill_total, 0.6; atol = 1.0e-9)
            @test isapprox(skill_test / skill_total, 0.4; atol = 1.0e-9)
        end
    end

    @testset "evals/tasks.json schema, rubrics, unseen isolation, and null-agent check" begin
        tasks_doc = EpiAwareSkills.JSON.parse(read(tasks_path, String))
        @test tasks_doc isa AbstractDict

        for key in (
                "schema_version",
                "description",
                "conditions",
                "reporting_metrics",
                "null_agent_sanity_check",
                "excluded_canonical_fixture_ids",
                "tasks",
            )
            @test haskey(tasks_doc, key)
        end

        conditions = Set(string.(tasks_doc["conditions"]))
        @test "with_skill" in conditions
        @test "without_skill" in conditions

        metrics = tasks_doc["reporting_metrics"]
        @test metrics isa AbstractDict
        for mkey in (
                "pass_at_k",
                "pass_pow_k",
                "paired_uplift",
                "recommended_k",
            )
            @test haskey(metrics, mkey)
        end
        @test Int(metrics["recommended_k"]) >= 3

        required_rubric_dims = (
            "final_artefacts",
            "recovery",
            "checklist_honesty",
            "trajectory_audit",
        )

        null_check = tasks_doc["null_agent_sanity_check"]
        @test null_check isa AbstractDict
        @test Float64(null_check["expected_total_score"]) == 0.0
        @test null_check["expected_pass"] === false
        @test !isempty(strip(string(null_check["description"])))
        null_dim_scores = null_check["dimension_scores"]
        @test null_dim_scores isa AbstractDict
        for dim in required_rubric_dims
            @test haskey(null_dim_scores, dim)
            @test Float64(null_dim_scores[dim]) == 0.0
        end

        # Collect canonical fixture basenames across all committed skills.
        canonical_files = Set{String}()
        skills_dir = joinpath(root, "skills")
        for skill_name in readdir(skills_dir)
            data_dir = joinpath(
                skills_dir,
                skill_name,
                "assets",
                "fixtures",
                "data"
            )
            isdir(data_dir) || continue
            for f in readdir(data_dir)
                push!(canonical_files, lowercase(f))
            end
        end
        @test !isempty(canonical_files)

        excluded_ids = Set(string.(tasks_doc["excluded_canonical_fixture_ids"]))
        for must_exclude in (
                "C1",
                "C4",
                "R1",
                "R2",
                "N1",
                "N3",
                "E0",
                "E3",
                "E4",
            )
            @test must_exclude in excluded_ids
        end

        tasks = tasks_doc["tasks"]
        @test tasks isa AbstractVector
        @test length(tasks) >= length(expected_task_skill_set)

        seen_task_ids = Set{String}()
        covered_skills = Set{String}()

        for t in tasks
            @test t isa AbstractDict
            for key in (
                    "id",
                    "title",
                    "primary_skill",
                    "skills",
                    "unseen_scenario",
                    "prompt",
                    "expected_artefacts",
                    "rubric",
                    "pass_threshold",
                )
                @test haskey(t, key)
            end

            tid = string(t["id"])
            @test !isempty(tid)
            @test !(tid in seen_task_ids)
            push!(seen_task_ids, tid)

            pskill = string(t["primary_skill"])
            @test isfile(joinpath(root, "skills", pskill, "SKILL.md"))
            task_skills = String[string(s) for s in t["skills"]]
            @test pskill in task_skills
            for s in task_skills
                @test isfile(joinpath(root, "skills", s, "SKILL.md"))
                push!(covered_skills, s)
            end

            scen = t["unseen_scenario"]
            @test scen isa AbstractDict
            ds_name = string(scen["dataset_name"])
            @test is_windows_safe_relpath(ds_name)
            @test !(lowercase(basename(ds_name)) in canonical_files)
            @test !occursin("assets/fixtures/reference/tier2", ds_name)
            @test scen["outside_canonical_fixtures"] === true
            @test !isempty(strip(string(scen["summary"])))

            prompt = strip(string(t["prompt"]))
            @test !isempty(prompt)
            @test !occursin("assets/fixtures/reference/tier2", prompt)

            artefacts = t["expected_artefacts"]
            @test artefacts isa AbstractVector
            @test !isempty(artefacts)
            for art in artefacts
                art_str = string(art)
                @test is_windows_safe_relpath(art_str)
                if pskill != "julia-workflow"
                    lower_art = lowercase(art_str)
                    @test !endswith(lower_art, ".jl")
                    @test !endswith(lower_art, ".py")
                    @test !endswith(lower_art, ".r")
                end
            end

            rubric = t["rubric"]
            @test rubric isa AbstractDict
            total_weight = 0.0
            null_weighted_total = 0.0
            for dim in required_rubric_dims
                @test haskey(rubric, dim)
                entry = rubric[dim]
                @test entry isa AbstractDict
                w = Float64(entry["weight"])
                @test 0.0 < w < 1.0
                total_weight += w
                criteria = entry["criteria"]
                @test criteria isa AbstractVector
                @test !isempty(criteria)
                for crit in criteria
                    @test !isempty(strip(string(crit)))
                end
                null_weighted_total += w * Float64(null_dim_scores[dim])
            end
            @test isapprox(total_weight, 1.0; atol = 1.0e-9)

            threshold = Float64(t["pass_threshold"])
            @test 0.5 <= threshold <= 1.0
            @test null_weighted_total == 0.0
            @test null_weighted_total < threshold
        end

        @test expected_task_skill_set ⊆ covered_skills
    end

    @testset "evals/README.md prose, links, and required documentation" begin
        prose_errors = String[]
        EpiAwareSkills._check_prose(readme_path, prose_errors)
        @test isempty(prose_errors)

        link_errors = String[]
        EpiAwareSkills._check_markdown_links(readme_path, link_errors)
        @test isempty(link_errors)

        readme_text = read(readme_path, String)
        @test occursin("triggers.json", readme_text)
        @test occursin("tasks.json", readme_text)
        @test occursin("pass@k", readme_text)
        @test occursin("pass^k", readme_text)
        @test occursin(r"null[- ]agent"i, readme_text)
        @test occursin("60/40", readme_text)
        @test occursin("without-skill", readme_text)
    end
end
