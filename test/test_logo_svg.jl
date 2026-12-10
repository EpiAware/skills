@testitem "ecosystem-compliant EpiAware hexagon SVG logo" tags = [:skills] begin
    using EpiAwareSkills: EpiAwareSkills
    using Test: @test, @testset

    root = pkgdir(EpiAwareSkills)
    logo_path = joinpath(root, "docs", "src", "assets", "logo.svg")
    org_logo_path = joinpath(root, "docs", "src", "assets", "epiaware-logo.svg")

    @test isfile(logo_path)
    @test isfile(org_logo_path)

    svg = read(logo_path, String)
    org_svg = read(org_logo_path, String)

    @testset "valid pure-vector SVG without placeholder or raster embeds" begin
        stripped = strip(svg)
        @test startswith(stripped, "<svg ")
        @test endswith(stripped, "</svg>")
        @test occursin("xmlns=\"http://www.w3.org/2000/svg\"", svg)
        @test occursin(r"viewBox=\"0 0 400 440\"", svg)
        @test ncodeunits(svg) <= 16_384
        @test !occursin("placeholder", lowercase(svg))
        @test !occursin("<image", lowercase(svg))
        @test !occursin("<script", lowercase(svg))
        @test !occursin("data:image/", lowercase(svg))
        @test !occursin("href=\"http", lowercase(svg))
    end

    @testset "accessibility metadata" begin
        @test occursin("role=\"img\"", svg)
        @test occursin(r"aria-label=\"[^\"]+\"", svg)
        @test occursin(r"<title>[^<]+</title>", svg)
        @test occursin(r"<desc>[^<]+</desc>", svg)
    end

    @testset "shared EpiAware hexagon geometry and light/dark-safe palette" begin
        hex_match = match(r"<polygon[^>]*points=\"([^\"]+)\"", org_svg)
        @test hex_match !== nothing
        @test occursin("points=\"$(hex_match.captures[1])\"", svg)

        # Transparent hexagon frame + mid-tone slate & saturated accents work on light and dark themes.
        @test occursin("fill=\"none\"", svg)
        for colour in ("#71809a", "#94a3b8", "#8b5cf6", "#0ea5e9", "#10b981", "#f43f5e")
            @test occursin(colour, lowercase(svg))
        end
    end

    @testset "favicon SVG and ICO assets" begin
        fav_svg_path = joinpath(root, "docs", "src", "assets", "favicon.svg")
        fav_ico_path = joinpath(root, "docs", "src", "assets", "favicon.ico")
        @test isfile(fav_svg_path)
        @test isfile(fav_ico_path)
        if isfile(fav_svg_path)
            fav_svg = read(fav_svg_path, String)
            @test occursin("xmlns=\"http://www.w3.org/2000/svg\"", fav_svg)
            @test occursin("viewBox=\"0 0 32 32\"", fav_svg)
            @test occursin(r"<title>[^<]+</title>", fav_svg)
            @test !occursin("<image", lowercase(fav_svg))
            @test !occursin("<script", lowercase(fav_svg))
        end
        if isfile(fav_ico_path)
            ico_bytes = read(fav_ico_path)
            @test length(ico_bytes) >= 22
            @test ico_bytes[1:4] == UInt8[0x00, 0x00, 0x01, 0x00]
        end
    end
end
