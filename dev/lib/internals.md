# Internal Documentation

Documentation for `EpiAwareSkills`'s internal interface.

## Contents
- [Internal Documentation](internals#Internal-Documentation)
    - [Contents](internals#contents)
    - [Index](internals#index)
    - [Internal API](internals#Internal-API)

## Index
- [`EpiAwareSkills.FIXTURE_SUITES`](#EpiAwareSkills.FIXTURE_SUITES)

## Internal API

EpiAwareSkills.FIXTURE_SUITES

```julia
FIXTURE_SUITES
```

Authoritative registry mapping each fixture-bearing skill slug to its generator submodule. Every registered module defines `generate(dir::AbstractString; seed_salt::Integer = 0)::Vector{String}`, returning written file paths with `SHA256SUMS` last.

**Examples**

```julia
julia> using EpiAwareSkills

julia> length(EpiAwareSkills.FIXTURE_SUITES) == 9
true
```
