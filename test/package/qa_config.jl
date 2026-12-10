# PACKAGE-OWNED — scaffold writes this once and never overwrites it.
#
# QA configuration values the managed `quality.jl` testset reads. Fill in the
# package-specific inputs the shared helpers need; the standard testset logic
# stays in `quality.jl` (managed). Edit freely.

using EpiAwareSkills

const QA_CONFIG = (
    # The module under test.
    mod = EpiAwareSkills,

    # Path to the isolated JET environment (see test/jet/Project.toml).
    jet_env = joinpath(@__DIR__, "..", "jet"),

    # Path to the isolated formatter environment (see
    # test/formatter/Project.toml).
    formatter_env = joinpath(@__DIR__, "..", "formatter"),

    # Per-check Aqua relaxations. Shared fixture-generation packages live in
    # `Project.toml` so parallel skill PRs share one manifest without merge
    # conflicts before every domain generator under `src/fixtures/` lands.
    aqua = (;
        stale_deps = (
            ignore = [
                :CensoredDistributions,
                :ComposableRecurrences,
                :Distributions,
                :Integrals,
                :LinearAlgebra,
                :Optim,
                :Printf,
                :Random,
                :ScoringRules,
                :Statistics,
            ],
        ),
    ),

    # ExplicitImports `ignore`: symbols the main module legitimately imports
    # non-publicly.
    ei_ignore = (),

    # Docstring `crossref_ignore`: upstream names docstrings link to via
    # `[`name`](@ref)`.
    crossref_ignore = (),

    # Extra docstring-format options.
    docstring = (;),

    # README section-structure check.
    readme = (; path = joinpath(@__DIR__, "..", "..")),

    # Check the managed docs/pages.jl is current with docs/docs_config.jl.
    docs_pages_in_sync = true,

    # Package extensions to ambiguity-check.
    extensions = (),
)
