@testitem "DOI syntax hygiene and zero private paper URLs across skills" tags = [:lint] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test

    root = pkgdir(EpiAwareSkills)
    doi_re = r"https://doi\.org/[^\s`'\"<>()\[\]]+"
    valid_doi_re = r"^https://doi\.org/10\.\d{4,9}/\S+$"
    found_dois = Ref(0)

    for (dir, _, files) in walkdir(joinpath(root, "skills"))
        for fname in sort(files)
            endswith(fname, ".md") || continue
            text = read(joinpath(dir, fname), String)
            @test !occursin("github.com/epinowcast/primarycensored-paper", text)
            @test !occursin("primarycensored.epiaware.org", text)
            for m in eachmatch(doi_re, text)
                url = String(rstrip(m.match, ('.', ',', ';', ':')))
                @test occursin(valid_doi_re, url)
                found_dois[] += 1
            end
        end
    end
    @test found_dois[] > 0
end
