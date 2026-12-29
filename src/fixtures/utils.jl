@doc raw"""
    FixtureUtils

Shared internal helpers composed from EpiAware and Julia ecosystem packages for
deterministic canonical fixture generation across `src/fixtures/*.jl`.
"""
module FixtureUtils

using ADTypes: AutoFiniteDiff, AutoForwardDiff
using CensoredDistributions: double_interval_censored
using ComposableRecurrences: Convolution, Recurrence, exponential_history,
    growth
using DelimitedFiles: writedlm
using Distributions: NegativeBinomial, Normal, Uniform,
    UnivariateDistribution, pdf, quantile
using FiniteDiff: finite_difference_gradient, finite_difference_hessian,
    finite_difference_jacobian
using ForwardDiff: ForwardDiff
using JSON: JSON
using LinearAlgebra: Symmetric, dot
using Optim: Optim
using Random: AbstractRNG
using ReparameterisedDistributions: reparameterise

const _STD_NORMAL = Normal(0.0, 1.0)

@doc raw"""
    censored_pmf(d, max_lag::Int; lag_start::Int = 0)

Discretise continuous delay or generation-interval distribution `d` on integer
lags `lag_start:max_lag` via `CensoredDistributions.double_interval_censored`
with a unit uniform primary window and right truncation at `max_lag + 1`,
normalised to sum to 1. Preserves generic element types (including
`ForwardDiff.Dual`).
"""
function censored_pmf(d, max_lag::Int; lag_start::Int = 0)
    c = double_interval_censored(
        d;
        primary_event = Uniform(0.0, 1.0),
        upper = Float64(max_lag + 1),
        interval = 1.0,
    )
    p = [pdf(c, Float64(l)) for l in lag_start:max_lag]
    return p ./ sum(p)
end

@doc raw"""
    nb2(mu::Real, phi::Real) -> NegativeBinomial

Construct a negative binomial with mean `mu` and variance `mu + mu^2 / phi` via
`ReparameterisedDistributions.reparameterise`, applying numerical floors
`mu >= 1e-10` and `phi >= 1e-6` so `logpdf` and `rand` stay finite during
optimisation and differentiation.
"""
function nb2(mu::Real, phi::Real)
    T = promote_type(typeof(mu), typeof(phi), Float64)
    return reparameterise(
        NegativeBinomial;
        mean = max(T(mu), T(1.0e-10)),
        dispersion = max(T(phi), T(1.0e-6)),
    )
end

@doc raw"""
    renewal_forward(R, history::AbstractVector{<:Real}, gi, w; completeness = nothing, dow = nothing)
    renewal_forward(R, I0::Real, gi, w; completeness = nothing, dow = nothing)

Run the deterministic renewal-to-observation forward operator using
`ComposableRecurrences.Recurrence(gi)` and `Convolution(w)`, optionally scaled
by a completeness vector and 7-day day-of-week profile `dow`. Passing scalar
initial incidence `I0` derives an exponential pre-day-1 seed history via
`ComposableRecurrences.growth` and `exponential_history` and returns
`(I_t, mu_t, seed_history, r0)`. Both methods preserve generic element types for
automatic differentiation.
"""
function renewal_forward(
        R::AbstractVector{<:Real},
        history::AbstractVector{<:Real},
        gi::AbstractVector{<:Real},
        w::AbstractVector{<:Real};
        completeness::Union{Nothing, AbstractVector{<:Real}} = nothing,
        dow::Union{Nothing, AbstractVector{<:Real}} = nothing,
    )
    inf = Recurrence(gi)(R; history = history)
    mu = Convolution(w)(inf; history = history)
    if completeness !== nothing
        mu = mu .* completeness
    end
    if dow !== nothing
        mu = [mu[t] * dow[mod1(t, 7)] for t in eachindex(mu)]
    end
    return (I_t = inf, mu_t = mu)
end

function renewal_forward(
        R::AbstractVector{<:Real},
        I0::Real,
        gi::AbstractVector{<:Real},
        w::AbstractVector{<:Real};
        completeness::Union{Nothing, AbstractVector{<:Real}} = nothing,
        dow::Union{Nothing, AbstractVector{<:Real}} = nothing,
    )
    h_len = max(length(gi), length(w) - 1)
    r0 = growth(Recurrence(gi), R[1]).rate
    seed_history = exponential_history(I0, r0, h_len)
    fwd = renewal_forward(
        R, seed_history, gi, w; completeness = completeness, dow = dow
    )
    return (
        I_t = fwd.I_t,
        mu_t = fwd.mu_t,
        seed_history = seed_history,
        r0 = r0,
    )
end

@doc raw"""
    optimize_checked(args...; kwargs...)

Call `Optim.optimize(args...; kwargs...)` and throw an error if
`!Optim.converged(res)` so silent unconverged iterates cannot enter committed
fixtures.
"""
function optimize_checked(args...; kwargs...)
    res = Optim.optimize(args...; kwargs...)
    Optim.converged(res) || error("Optim.optimize failed to converge:\n$res")
    return res
end

# Standard errors stay by hand, as no EpiAware package gives them.
@doc raw"""
    mle_cov(nll, θ̂::AbstractVector{<:Real}, ad = AutoForwardDiff()) -> Matrix{Float64}

Compute the inverse-Hessian asymptotic covariance matrix at MLE `θ̂`.

Dispatches on the `ADTypes` backend `ad`:
- `AutoForwardDiff()` (default): `FiniteDiff.finite_difference_jacobian` over
  `ForwardDiff.gradient(nll, x)`, avoiding nested `Dual` calls through
  incomplete-gamma CDFs while preserving near-exact precision.
- `AutoFiniteDiff()`: direct `FiniteDiff.finite_difference_hessian(nll, x)` for
  likelihoods whose special functions lack a first-order `ForwardDiff.Dual` rule.
"""
function mle_cov(
        nll,
        θ̂::AbstractVector{<:Real},
        ::AutoForwardDiff = AutoForwardDiff(),
    )::Matrix{Float64}
    x = Float64.(θ̂)
    H = finite_difference_jacobian(v -> ForwardDiff.gradient(nll, v), x)
    H_sym = Symmetric(0.5 .* (H .+ H'))
    return Matrix{Float64}(inv(H_sym))
end

function mle_cov(
        nll,
        θ̂::AbstractVector{<:Real},
        ::AutoFiniteDiff,
    )::Matrix{Float64}
    x = Float64.(θ̂)
    H = finite_difference_hessian(nll, x)
    H_sym = Symmetric(0.5 .* (H .+ H'))
    return Matrix{Float64}(inv(H_sym))
end

@doc raw"""
    delta_se(g, θ̂::AbstractVector{<:Real}, Σ::AbstractMatrix{<:Real}, ad = AutoForwardDiff()) -> Float64

Compute the delta-method standard error of scalar summary `g(θ)` at `θ̂` with
parameter covariance `Σ`, using `ForwardDiff.gradient` for `AutoForwardDiff()`
(default) or `FiniteDiff.finite_difference_gradient` for `AutoFiniteDiff()`.
"""
function delta_se(
        g,
        θ̂::AbstractVector{<:Real},
        Σ::AbstractMatrix{<:Real},
        ::AutoForwardDiff = AutoForwardDiff(),
    )::Float64
    grad = Float64.(ForwardDiff.gradient(g, Float64.(θ̂)))
    v = dot(grad, Σ * grad)
    return sqrt(max(0.0, Float64(v)))
end

function delta_se(
        g,
        θ̂::AbstractVector{<:Real},
        Σ::AbstractMatrix{<:Real},
        ::AutoFiniteDiff,
    )::Float64
    grad = Float64.(finite_difference_gradient(g, Float64.(θ̂)))
    v = dot(grad, Σ * grad)
    return sqrt(max(0.0, Float64(v)))
end

function _normalize_json(val)
    if val === nothing || val isa Missing || val isa Bool || val isa Integer
        return val
    elseif val isa AbstractFloat
        return isfinite(val) ? round(Float64(val); sigdigits = 12) : nothing
    elseif val isa Real
        return _normalize_json(Float64(val))
    elseif val isa AbstractString || val isa Symbol
        return String(val)
    elseif val isa AbstractVector || val isa Tuple
        return Any[_normalize_json(x) for x in val]
    elseif val isa NamedTuple
        out = JSON.Object{String, Any}()
        for k in keys(val)
            out[String(k)] = _normalize_json(getproperty(val, k))
        end
        return out
    elseif val isa AbstractDict
        out = JSON.Object{String, Any}()
        for k in sort!(collect(keys(val)); by = string)
            out[string(k)] = _normalize_json(val[k])
        end
        return out
    else
        error("Unsupported JSON value type: $(typeof(val))")
    end
end

@doc raw"""
    save_json(path::AbstractString, obj) -> String

Write `obj` deterministically to `path` as 2-space pretty JSON with sorted
dictionary keys, 12-significant-digit floats, `NaN`/`Inf` mapped to `null`,
and short scalar arrays inlined (`inline_limit = 9`).
"""
function save_json(path::AbstractString, obj)::String
    mkpath(dirname(path))
    open(path, "w") do io
        JSON.json(io, _normalize_json(obj); pretty = 2, inline_limit = 9)
        write(io, '\n')
    end
    return String(path)
end

@doc raw"""
    write_csv(path::AbstractString, header::AbstractVector{<:AbstractString}, rows) -> String

Write a comma-delimited CSV file with `header` and `rows` via
`DelimitedFiles.writedlm`.
"""
function write_csv(
        path::AbstractString,
        header::AbstractVector{<:AbstractString},
        rows::AbstractVecOrMat,
    )::String
    mkpath(dirname(path))
    open(path, "w") do io
        writedlm(io, permutedims(header), ',')
        isempty(rows) || writedlm(io, rows, ',')
    end
    return String(path)
end

# These draws stay by hand, so that a seed gives the same numbers on every Julia
# version. `rand(rng, d)` and `randperm` can change between versions.
@doc raw"""
    inv_draw(rng::AbstractRNG, d::UnivariateDistribution)

Draw from `d` using inverse-CDF sampling on a single `Float64` `rand(rng)`
uniform so outputs stay bit-identical across Julia versions.
"""
@inline function inv_draw(rng::AbstractRNG, d::UnivariateDistribution)
    u = clamp(rand(rng), 1.0e-12, 1.0 - 1.0e-12)
    return quantile(d, u)
end

@doc raw"""
    inv_randn(rng::AbstractRNG) -> Float64

Draw a standard normal variate via [`inv_draw`](@ref) using `rand(rng)` only.
"""
@inline inv_randn(rng::AbstractRNG)::Float64 = inv_draw(rng, _STD_NORMAL)

@doc raw"""
    inv_perm(rng::AbstractRNG, n::Integer) -> Vector{Int}

Generate a deterministic permutation of `1:n` using `rand(rng)` keys so order
does not drift across Julia versions.
"""
function inv_perm(rng::AbstractRNG, n::Integer)::Vector{Int}
    return sortperm(Float64[rand(rng) for _ in 1:n])
end

end
