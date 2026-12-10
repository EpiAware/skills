@testitem "v0.1 domain skills literature DOI signposts" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)

    expected_dois = Dict(
        joinpath("skills", "nowcasting", "references", "02-specification-and-scaling.md") => [
            "https://doi.org/10.1111/biom.12194",
            "https://doi.org/10.1371/journal.pcbi.1007735",
            "https://doi.org/10.1371/journal.pcbi.1011394",
            "https://doi.org/10.1371/journal.pcbi.1012021",
            "https://doi.org/10.12688/wellcomeopenres.25027.1",
        ],
        joinpath("skills", "nowcasting", "references", "04-fit-and-diagnose.md") => [
            "https://doi.org/10.12688/wellcomeopenres.25027.1",
        ],
        joinpath("skills", "nowcasting", "references", "handoff-contracts.md") => [
            "https://doi.org/10.1371/journal.pcbi.1012021",
        ],
        joinpath("skills", "nowcasting", "references", "nowcasting-pitfalls.md") => [
            "https://doi.org/10.1371/journal.pcbi.1011394",
            "https://doi.org/10.1002/bimj.202000112",
        ],
        joinpath("skills", "delay-distribution", "references", "bias-decision-tree.md") => [
            "https://doi.org/10.1371/journal.pcbi.1012520",
            "https://doi.org/10.1101/2024.01.12.24301247",
        ],
        joinpath(
            "skills",
            "delay-distribution",
            "references",
            "02-specification-and-scaling.md",
        ) => [
            "https://doi.org/10.5281/zenodo.13632838",
        ],
        joinpath("skills", "delay-distribution", "references", "modelling-pitfalls.md") => [
            "https://doi.org/10.1101/2024.01.12.24301247",
            "https://doi.org/10.5281/zenodo.13632838",
        ],
        joinpath("skills", "rt-estimation", "SKILL.md") => [
            "https://doi.org/10.1371/journal.pcbi.1008409",
        ],
        joinpath("skills", "rt-estimation", "references", "gostic-best-practices.md") => [
            "https://doi.org/10.1371/journal.pcbi.1008409",
            "https://doi.org/10.1093/aje/kwt133",
            "https://doi.org/10.1093/aje/kwh255",
            "https://doi.org/10.12688/wellcomeopenres.16006.2",
            "https://doi.org/10.1371/journal.pcbi.1011653",
            "https://doi.org/10.1371/journal.pcbi.1012021",
        ],
        joinpath("skills", "rt-estimation", "references", "02-specification.md") => [
            "https://doi.org/10.12688/wellcomeopenres.16006.2",
            "https://doi.org/10.1371/journal.pcbi.1011653",
            "https://doi.org/10.1371/journal.pcbi.1012021",
        ],
        joinpath("skills", "forecast-evaluation", "references", "scoring-guide.md") => [
            "https://doi.org/10.1371/journal.pcbi.1008618",
            "https://doi.org/10.1198/016214506000001437",
            "https://doi.org/10.1007/s11749-008-0114-x",
            "https://doi.org/10.1175/MWR-D-14-00269.1",
            "https://doi.org/10.1371/journal.pcbi.1011393",
            "https://doi.org/10.1214/16-STS588",
            "https://doi.org/10.1371/journal.pcbi.1006785",
            "https://doi.org/10.1111/j.1541-0420.2009.01191.x",
            "https://doi.org/10.18637/jss.v110.i08",
        ],
    )

    @testset "expected verified DOIs present in each skill reference" begin
        for (rel, dois) in sort!(collect(expected_dois); by = first)
            path = joinpath(root, rel)
            @test isfile(path)
            text = read(path, String)
            for doi in dois
                @test occursin(doi, text)
            end
        end
    end

    @testset "DOI syntax hygiene and no private paper URLs across skills" begin
        doi_re = r"https://doi\.org/[^\s`'\"<>()\[\]]+"
        valid_doi_re = r"^https://doi\.org/10\.\d{4,9}/\S+$"
        found_dois = 0
        for (dir, _, files) in walkdir(joinpath(root, "skills"))
            for fname in sort(files)
                endswith(fname, ".md") || continue
                text = read(joinpath(dir, fname), String)
                @test !occursin("github.com/epinowcast/primarycensored-paper", text)
                for m in eachmatch(doi_re, text)
                    url = String(rstrip(m.match, ('.', ',', ';', ':')))
                    @test occursin(valid_doi_re, url)
                    found_dois += 1
                end
            end
        end
        @test found_dois >= 25
    end
end
