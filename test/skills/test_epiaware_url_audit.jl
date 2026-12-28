@testitem "epiaware-packages URL and llms.txt audit (offline)" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @test_throws, @testset

    root = pkgdir(EpiAwareSkills)
    script_path = joinpath(root, "dev", "audit_epiaware_urls.jl")
    @test isfile(script_path)

    audit_mod = Module(:EpiawareUrlAuditTestSandbox)
    Base.include(audit_mod, script_path)
    A = audit_mod.EpiawareUrlAudit

    @testset "extracts all 13 package roots and tutorial docs URLs from skills/epiaware-packages" begin
        skill_dir = joinpath(root, "skills", "epiaware-packages")
        refs = A.extract_epiaware_docs_urls(skill_dir)
        urls = Set(r.url for r in refs)
        expected_root_urls = Set(
            [
                "https://censoreddistributions.epiaware.org/stable/",
                "https://composeddistributions.epiaware.org/dev/",
                "https://convolveddistributions.epiaware.org/stable/",
                "https://modifieddistributions.epiaware.org/dev/",
                "https://lowereddistributions.epiaware.org/stable/",
                "https://reparameteriseddistributions.epiaware.org/stable/",
                "https://distributionsinference.epiaware.org/stable/",
                "https://composablerecurrences.epiaware.org/dev/",
                "https://composableturingidmodels.epiaware.org/stable/",
                "https://epiaware.org/ScoringRules.jl/stable/",
                "https://composabletimeseries.epiaware.org/dev/",
                "https://generationtime.epiaware.org/dev/",
                "https://reproductionnumber.epiaware.org/dev/",
            ],
        )
        @test issubset(expected_root_urls, urls)
        @test length(urls) >= 17
        @test length(Set(A.llms_txt_url(u) for u in urls)) == 13
        @test all(r -> !occursin('\\', r.file), refs)
        @test all(r -> startswith(r.file, "references/"), refs)
    end

    @testset "URL extraction filters edge cases cleanly" begin
        mktempdir() do dir
            write(
                joinpath(dir, "sample.md"),
                """
                # Sample

                - Valid subdomain stable: `https://foo.epiaware.org/stable/`.
                - Valid subdomain dev: `https://baz.epiaware.org/dev/`.
                - Valid subpage: https://foo.epiaware.org/stable/tutorials/intro.html,
                - Valid root project path: `https://epiaware.org/Bar.jl/stable`
                - Ignore unstable: `https://foo.epiaware.org/unstable/`
                - Ignore prefix match: `https://foo.epiaware.org/stable-v2/`
                - Ignore dev prefix match: `https://foo.epiaware.org/dev-v2/`
                - Ignore query match: `https://epiaware.org/search?path=/stable/`
                - Ignore spoofed domain: `https://evil-epiaware.org/stable/`
                - Ignore GitHub: `https://github.com/EpiAware/Foo.jl`
                """,
            )
            refs = A.extract_epiaware_docs_urls(dir)
            urls = [r.url for r in refs]
            @test urls == [
                "https://baz.epiaware.org/dev/",
                "https://epiaware.org/Bar.jl/stable",
                "https://foo.epiaware.org/stable/",
                "https://foo.epiaware.org/stable/tutorials/intro.html",
            ]
        end
    end

    @testset "llms_txt_url derivation" begin
        @test A.llms_txt_url("https://censoreddistributions.epiaware.org/stable/") ==
            "https://censoreddistributions.epiaware.org/stable/llms.txt"
        @test A.llms_txt_url("https://epiaware.org/ScoringRules.jl/stable/") ==
            "https://epiaware.org/ScoringRules.jl/stable/llms.txt"
        @test A.llms_txt_url(
            "https://composablerecurrences.epiaware.org/dev/tutorials/",
        ) == "https://composablerecurrences.epiaware.org/dev/llms.txt"
        @test A.llms_txt_url("https://epiaware.org/Bar.jl/stable") ==
            "https://epiaware.org/Bar.jl/stable/llms.txt"
        @test A.llms_txt_url("https://epiaware.org/Bar.jl/dev") ==
            "https://epiaware.org/Bar.jl/dev/llms.txt"
        @test_throws ArgumentError A.llms_txt_url("https://epiaware.org/Bar.jl/v0.1/")
    end

    @testset "retry and classification logic" begin
        @test A.is_transient_status(nothing)
        @test A.is_transient_status(429)
        @test A.is_transient_status(503)
        @test !A.is_transient_status(200)
        @test !A.is_transient_status(404)

        sleeps = Float64[]
        noop_sleep(dt) = push!(sleeps, Float64(dt))

        # Immediate 200 succeeds in 1 attempt without sleeping.
        res_ok = A.check_url_with_retries(
            "https://foo.epiaware.org/stable/";
            fetcher = (u; timeout) -> (status = 200, error = nothing),
            retries = 3,
            retry_delay = 1.0,
            sleep_fn = noop_sleep,
        )
        @test res_ok.outcome == :ok
        @test res_ok.status == 200
        @test res_ok.attempts == 1
        @test isempty(sleeps)

        # Transient error followed by 200 recovers on retry.
        calls = Ref(0)
        res_recover = A.check_url_with_retries(
            "https://foo.epiaware.org/stable/";
            fetcher = (u; timeout) -> begin
                calls[] += 1
                if calls[] == 1
                    return (status = nothing, error = "timeout")
                elseif calls[] == 2
                    return (status = 503, error = "Service Unavailable")
                end
                return (status = 200, error = nothing)
            end,
            retries = 3,
            retry_delay = 1.5,
            sleep_fn = noop_sleep,
        )
        @test res_recover.outcome == :ok
        @test res_recover.attempts == 3
        @test sleeps == [1.5, 3.0]

        # Permanent 404 is not retried.
        empty!(sleeps)
        res_404 = A.check_url_with_retries(
            "https://foo.epiaware.org/stable/";
            fetcher = (u; timeout) -> (status = 404, error = nothing),
            retries = 3,
            retry_delay = 1.0,
            sleep_fn = noop_sleep,
        )
        @test res_404.outcome == :broken
        @test res_404.status == 404
        @test res_404.attempts == 1
        @test isempty(sleeps)

        # Exhausted transient errors report :transient.
        empty!(sleeps)
        res_trans = A.check_url_with_retries(
            "https://foo.epiaware.org/stable/";
            fetcher = (u; timeout) -> (status = 502, error = "Bad Gateway"),
            retries = 2,
            retry_delay = 0.5,
            sleep_fn = noop_sleep,
        )
        @test res_trans.outcome == :transient
        @test res_trans.status == 502
        @test res_trans.attempts == 2
        @test sleeps == [0.5]
    end

    @testset "audit_epiaware_urls exit codes and report formatting" begin
        skill_dir = joinpath(root, "skills", "epiaware-packages")
        noop_sleep(_) = nothing

        # All stable URLs 200; only one llms.txt published.
        report_ok = A.audit_epiaware_urls(
            skill_dir;
            fetcher = (u; timeout) -> begin
                if endswith(u, "/llms.txt")
                    if occursin("censoreddistributions", u)
                        return (status = 200, error = nothing)
                    end
                    return (status = 404, error = nothing)
                end
                return (status = 200, error = nothing)
            end,
            retries = 2,
            retry_delay = 0.0,
            sleep_fn = noop_sleep,
        )
        n_docs = length(
            Set(r.url for r in A.extract_epiaware_docs_urls(skill_dir))
        )
        @test length(report_ok.docs_results) == n_docs
        @test length(report_ok.llms_results) == 13
        @test A.exit_code(report_ok) == 0
        @test A.exit_code(report_ok; require_llms = true) == 1
        md = A.format_report(report_ok)
        @test occursin("$(n_docs)/$(n_docs)", md)
        @test occursin("1/13", md)
        @test occursin("llms.txt", md)

        # Broken stable URL fails even when allow_transient is true.
        report_broken = A.audit_epiaware_urls(
            skill_dir;
            fetcher = (u; timeout) -> begin
                if occursin(
                        "ScoringRules.jl/stable/",
                        u
                    ) && !endswith(u, "/llms.txt")
                    return (status = 404, error = nothing)
                end
                return (status = 200, error = nothing)
            end,
            retries = 2,
            retry_delay = 0.0,
            sleep_fn = noop_sleep,
        )
        @test A.exit_code(report_broken) == 1
        @test A.exit_code(report_broken; allow_transient = true) == 1

        # Transient stable error exits 2 strictly and 0 with allow_transient.
        report_trans = A.audit_epiaware_urls(
            skill_dir;
            fetcher = (u; timeout) -> begin
                if occursin(
                        "ScoringRules.jl/stable/",
                        u
                    ) && !endswith(u, "/llms.txt")
                    return (status = nothing, error = "connection reset")
                end
                return (status = 200, error = nothing)
            end,
            retries = 2,
            retry_delay = 0.0,
            sleep_fn = noop_sleep,
        )
        @test A.exit_code(report_trans) == 2
        @test A.exit_code(report_trans; allow_transient = true) == 0
        md_trans = A.format_report(report_trans; allow_transient = true)
        @test occursin("transient", lowercase(md_trans))

        # Empty skill directory fails cleanly.
        mktempdir() do empty_dir
            report_empty = A.audit_epiaware_urls(
                empty_dir;
                fetcher = (u; timeout) -> (status = 200, error = nothing),
                sleep_fn = noop_sleep,
            )
            @test isempty(report_empty.docs_results)
            @test A.exit_code(report_empty) == 1
        end
    end

    @testset "CLI option parsing" begin
        opts = A.parse_cli_args(
            [
                "--skill-dir",
                "custom/dir",
                "--retries",
                "4",
                "--retry-delay",
                "1.5",
                "--timeout",
                "30",
                "--allow-transient",
                "--require-llms",
                "--summary-file",
                "summary.md",
            ],
        )
        @test opts.skill_dir == "custom/dir"
        @test opts.retries == 4
        @test opts.retry_delay == 1.5
        @test opts.timeout == 30.0
        @test opts.allow_transient
        @test opts.require_llms
        @test opts.summary_file == "summary.md"
        @test !opts.show_help
        @test_throws ArgumentError A.parse_cli_args(["--unknown-flag"])
        @test_throws ArgumentError A.parse_cli_args(["--retries", "0"])
    end

    @testset "scheduled workflow and developer docs" begin
        wf_path = joinpath(
            root,
            ".github",
            "workflows",
            "epiaware-packages-url-audit.yml"
        )
        @test isfile(wf_path)
        wf_text = read(wf_path, String)
        @test !occursin("MANAGED by EpiAwarePackageTools.scaffold", wf_text)
        @test occursin("schedule:", wf_text)
        @test occursin("workflow_dispatch:", wf_text)
        @test occursin("dev/audit_epiaware_urls.jl", wf_text)

        dev_doc = joinpath(root, "docs", "src", "developer", "index.md")
        dev_text = read(dev_doc, String)
        @test occursin("dev/audit_epiaware_urls.jl", dev_text)
        @test occursin("epiaware-packages-url-audit.yml", dev_text)
        @test occursin("llms.txt", dev_text)
    end
end
