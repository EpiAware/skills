# Deterministic generator and verifier for `skills/delay-distribution/assets/fixtures/`.
# Uses registered CensoredDistributions.jl v0.2.22 with pre-aggregated
# unique-interval likelihood evaluation for fast CI verification.

"""
    DelayDistributionFixtures

Internal generator and verification helpers for the `delay-distribution` skill
static CSV and JSON fixture suite under `skills/delay-distribution/assets/fixtures/`.
"""
module DelayDistributionFixtures

using CensoredDistributions:
    AnalyticalSolver,
    ExponentiallyTilted,
    NumericSolver,
    double_interval_censored,
    primary_censored
using Distributions:
    Gamma,
    LogNormal,
    Normal,
    Uniform,
    UnivariateDistribution,
    Weibull,
    ccdf,
    cdf,
    logpdf,
    pdf,
    scale,
    shape
using Integrals: QuadGKJL
using JSON: JSON
using Printf: @printf, @sprintf
using Random: MersenneTwister
using SHA: sha256
using Statistics: mean, quantile, std

const FIXTURE_IDS = (
    "C1_dic_daily_short",
    "C2_dic_mixed_windows",
    "C3_rcens_dic",
    "C4_outbreak_trunc_partial",
    "F1e_dic_tilted_primary",
    "F5_serial_interval_signed",
)

const DelayRow = NamedTuple{
    (:p_l, :p_u, :s_l, :s_u, :is_rc, :cutoff),
    Tuple{Float64, Float64, Float64, Float64, Int, Float64},
}

const AggCell = NamedTuple{
    (:wp, :lo, :raw_hi, :d_val, :hi_bin_edge, :is_rc, :cnt),
    Tuple{Float64, Float64, Float64, Float64, Float64, Int, Int},
}

# ---------------------------------------------------------------------------
# Deterministic sorted-key JSON writer
# ---------------------------------------------------------------------------

function _json_escape(s::AbstractString)::String
    io = IOBuffer()
    write(io, '"')
    for c in s
        if c == '"'
            write(io, "\\\"")
        elseif c == '\\'
            write(io, "\\\\")
        elseif c == '\n'
            write(io, "\\n")
        elseif c == '\r'
            write(io, "\\r")
        elseif c == '\t'
            write(io, "\\t")
        else
            write(io, c)
        end
    end
    write(io, '"')
    return String(take!(io))
end

function _write_json(io::IO, val, indent::Int = 0)::Nothing
    pad = " "^indent
    if val === nothing
        write(io, "null")
    elseif val isa Bool
        write(io, val ? "true" : "false")
    elseif val isa Integer
        print(io, val)
    elseif val isa AbstractFloat
        if isnan(val) || isinf(val)
            write(io, "null")
        else
            @printf(io, "%.12g", Float64(val))
        end
    elseif val isa AbstractString
        write(io, _json_escape(val))
    elseif val isa AbstractVector || val isa Tuple
        if isempty(val)
            write(io, "[]")
        elseif all(x -> x isa Number || x isa AbstractString || x isa Bool || x === nothing, val) &&
                length(val) <= 8
            write(io, "[")
            for (i, item) in enumerate(val)
                i > 1 && write(io, ", ")
                _write_json(io, item, indent)
            end
            write(io, "]")
        else
            write(io, "[\n")
            for (i, item) in enumerate(val)
                write(io, " "^(indent + 2))
                _write_json(io, item, indent + 2)
                i < length(val) && write(io, ",")
                write(io, "\n")
            end
            write(io, pad, "]")
        end
    elseif val isa AbstractDict
        ks = sort!(collect(keys(val)); by = string)
        if isempty(ks)
            write(io, "{}")
        else
            write(io, "{\n")
            for (i, k) in enumerate(ks)
                write(io, " "^(indent + 2), _json_escape(string(k)), ": ")
                _write_json(io, val[k], indent + 2)
                i < length(ks) && write(io, ",")
                write(io, "\n")
            end
            write(io, pad, "}")
        end
    else
        error("Unsupported JSON value type: $(typeof(val))")
    end
    return nothing
end

function _save_json(path::AbstractString, obj)::String
    mkpath(dirname(path))
    open(path, "w") do io
        _write_json(io, obj, 0)
        write(io, "\n")
    end
    return String(path)
end

# ---------------------------------------------------------------------------
# Pure-Julia 2D Nelder-Mead + central-difference observed Fisher SEs
# ---------------------------------------------------------------------------

function _nelder_mead(
        f,
        x0::Vector{Float64};
        maxiter::Int = 2500,
        tol::Float64 = 1.0e-11,
    )::Tuple{Vector{Float64}, Float64}
    n = length(x0)
    simplex = Vector{Vector{Float64}}(undef, n + 1)
    simplex[1] = copy(x0)
    for i in 1:n
        v = copy(x0)
        v[i] += abs(v[i]) > 1.0e-3 ? 0.08 * abs(v[i]) : 0.08
        simplex[i + 1] = v
    end
    safe_f(x) = begin
        val = try
            Float64(f(x))
        catch
            Inf
        end
        isfinite(val) ? val : 1.0e30
    end
    fvals = Float64[safe_f(v) for v in simplex]
    for _ in 1:maxiter
        ord = sortperm(fvals)
        simplex = simplex[ord]
        fvals = fvals[ord]
        if fvals[end] - fvals[1] < tol &&
                maximum(maximum(abs.(simplex[i] .- simplex[1])) for i in 2:(n + 1)) < 1.0e-8
            break
        end
        centroid = zeros(Float64, n)
        for i in 1:n
            centroid .+= simplex[i]
        end
        centroid ./= n

        xr = centroid .+ (centroid .- simplex[end])
        fr = safe_f(xr)
        if fvals[1] <= fr < fvals[n]
            simplex[end] = xr
            fvals[end] = fr
        elseif fr < fvals[1]
            xe = centroid .+ 2.0 .* (xr .- centroid)
            fe = safe_f(xe)
            if fe < fr
                simplex[end] = xe
                fvals[end] = fe
            else
                simplex[end] = xr
                fvals[end] = fr
            end
        else
            xc = if fr < fvals[end]
                centroid .+ 0.5 .* (xr .- centroid)
            else
                centroid .+ 0.5 .* (simplex[end] .- centroid)
            end
            fc = safe_f(xc)
            if fc < min(fr, fvals[end])
                simplex[end] = xc
                fvals[end] = fc
            else
                for i in 2:(n + 1)
                    simplex[i] = simplex[1] .+ 0.5 .* (simplex[i] .- simplex[1])
                    fvals[i] = safe_f(simplex[i])
                end
            end
        end
    end
    return simplex[1], fvals[1]
end

function _hessian_2d(f, θ::Vector{Float64}; h::Float64 = 1.0e-4)::Tuple{Float64, Float64, Float64}
    f0 = Float64(f(θ))
    e1 = [h, 0.0]
    e2 = [0.0, h]
    h11 = (Float64(f(θ .+ e1)) - 2.0 * f0 + Float64(f(θ .- e1))) / (h^2)
    h22 = (Float64(f(θ .+ e2)) - 2.0 * f0 + Float64(f(θ .- e2))) / (h^2)
    h12 = (
        Float64(f(θ .+ e1 .+ e2)) - Float64(f(θ .+ e1 .- e2)) -
            Float64(f(θ .- e1 .+ e2)) + Float64(f(θ .- e1 .- e2))
    ) / (4.0 * h^2)
    return (h11, h12, h22)
end

function _cov_2d(f, θ::Vector{Float64})::Tuple{Float64, Float64, Float64}
    h11, h12, h22 = _hessian_2d(f, θ)
    det_h = h11 * h22 - h12^2
    (det_h > 0.0 && h11 > 0.0 && h22 > 0.0) ||
        error("Non-PD Hessian at MLE: H=($h11, $h12, $h22)")
    inv_det = 1.0 / det_h
    return (h22 * inv_det, -h12 * inv_det, h11 * inv_det)
end

function _delta_se(
        g,
        θ::Vector{Float64},
        cov::Tuple{Float64, Float64, Float64};
        h::Float64 = 1.0e-5,
    )::Float64
    g1 = (Float64(g(θ .+ [h, 0.0])) - Float64(g(θ .- [h, 0.0]))) / (2.0 * h)
    g2 = (Float64(g(θ .+ [0.0, h])) - Float64(g(θ .- [0.0, h]))) / (2.0 * h)
    c11, c12, c22 = cov
    v = g1 * g1 * c11 + 2.0 * g1 * g2 * c12 + g2 * g2 * c22
    return sqrt(max(0.0, v))
end

# ---------------------------------------------------------------------------
# Distribution family helpers
# ---------------------------------------------------------------------------

_make_dist(::Type{LogNormal}, θ::Vector{Float64}) = LogNormal(θ[1], exp(θ[2]))
_to_unconstrained(d::LogNormal) = Float64[d.μ, log(d.σ)]
_family_name(::Type{<:LogNormal}) = "LogNormal"
_param_dict(d::LogNormal) = Dict{String, Float64}("meanlog" => Float64(d.μ), "sdlog" => Float64(d.σ))

_make_dist(::Type{Gamma}, θ::Vector{Float64}) = Gamma(exp(θ[1]), exp(θ[2]))
_to_unconstrained(d::Gamma) = Float64[log(shape(d)), log(scale(d))]
_family_name(::Type{<:Gamma}) = "Gamma"
_param_dict(d::Gamma) = Dict{String, Float64}(
    "shape" => Float64(shape(d)),
    "scale" => Float64(scale(d)),
    "rate" => 1.0 / Float64(scale(d)),
)

_make_dist(::Type{Weibull}, θ::Vector{Float64}) = Weibull(exp(θ[1]), exp(θ[2]))
_to_unconstrained(d::Weibull) = Float64[log(shape(d)), log(scale(d))]
_family_name(::Type{<:Weibull}) = "Weibull"
_param_dict(d::Weibull) = Dict{String, Float64}(
    "shape" => Float64(shape(d)),
    "scale" => Float64(scale(d)),
)

_make_dist(::Type{Normal}, θ::Vector{Float64}) = Normal(θ[1], exp(θ[2]))
_to_unconstrained(d::Normal) = Float64[d.μ, log(d.σ)]
_family_name(::Type{<:Normal}) = "Normal"
_param_dict(d::Normal) = Dict{String, Float64}("mean" => Float64(d.μ), "sd" => Float64(d.σ))

function _summary_dict(d::UnivariateDistribution)::Dict{String, Float64}
    return Dict{String, Float64}(
        "mean" => Float64(mean(d)),
        "sd" => Float64(std(d)),
        "q50" => Float64(quantile(d, 0.5)),
        "q95" => Float64(quantile(d, 0.95)),
    )
end

function _fit_reference_mle(::Type{D}, nll_fn, θ0::Vector{Float64})::Dict{String, Any} where {D}
    θ_hat, nll_min = _nelder_mead(nll_fn, θ0)
    θ_hat, nll_min = _nelder_mead(nll_fn, θ_hat; maxiter = 1500, tol = 1.0e-13)
    cov = _cov_2d(nll_fn, θ_hat)
    d_hat = _make_dist(D, θ_hat)
    m_hat = Float64(mean(d_hat))
    s_hat = Float64(std(d_hat))
    q50_hat = Float64(quantile(d_hat, 0.5))
    q95_hat = Float64(quantile(d_hat, 0.95))
    se_mean = _delta_se(θ -> mean(_make_dist(D, θ)), θ_hat, cov)
    se_sd = _delta_se(θ -> std(_make_dist(D, θ)), θ_hat, cov)
    se_q50 = _delta_se(θ -> quantile(_make_dist(D, θ), 0.5), θ_hat, cov)
    se_q95 = _delta_se(θ -> quantile(_make_dist(D, θ), 0.95), θ_hat, cov)
    z95 = 1.959963984540054
    return Dict{String, Any}(
        "family" => _family_name(D),
        "loglik" => -nll_min,
        "params" => _param_dict(d_hat),
        "mean" => m_hat,
        "sd" => s_hat,
        "q50" => q50_hat,
        "q95" => q95_hat,
        "se" => Dict{String, Float64}(
            "mean" => se_mean,
            "sd" => se_sd,
            "q50" => se_q50,
            "q95" => se_q95,
        ),
        "ci95" => Dict{String, Vector{Float64}}(
            "mean" => [m_hat - z95 * se_mean, m_hat + z95 * se_mean],
            "sd" => [s_hat - z95 * se_sd, s_hat + z95 * se_sd],
            "q50" => [q50_hat - z95 * se_q50, q50_hat + z95 * se_q50],
            "q95" => [q95_hat - z95 * se_q95, q95_hat + z95 * se_q95],
        ),
        "ci95_width" => Dict{String, Float64}(
            "mean" => 2.0 * z95 * se_mean,
            "sd" => 2.0 * z95 * se_sd,
            "q50" => 2.0 * z95 * se_q50,
            "q95" => 2.0 * z95 * se_q95,
        ),
    )
end

# ---------------------------------------------------------------------------
# Pre-aggregated exact DIC likelihood (orders of magnitude faster in CI)
# ---------------------------------------------------------------------------

function _aggregate_rows(
        rows::AbstractVector{DelayRow};
        signed_support::Bool = false,
    )::Vector{AggCell}
    counts = Dict{Tuple{Float64, Float64, Float64, Float64, Float64, Int}, Int}()
    for row in rows
        wp = round(row.p_u - row.p_l; digits = 8)
        if row.is_rc == 1
            d_val = round(row.cutoff - row.p_l; digits = 8)
            key = (wp, 0.0, 0.0, d_val, 0.0, 1)
        else
            lo = signed_support ? round(row.s_l - row.p_l; digits = 8) :
                round(max(0.0, row.s_l - row.p_l); digits = 8)
            raw_hi = signed_support ? round(row.s_u - row.p_l; digits = 8) :
                round(max(0.0, row.s_u - row.p_l); digits = 8)
            d_val = isnan(row.cutoff) ? NaN : round(row.cutoff - row.p_l; digits = 8)
            hi_edge = if isnan(row.cutoff)
                NaN
            else
                ws = row.s_u - row.s_l
                round((floor(row.cutoff / ws) + 1.0) * ws - row.p_l; digits = 8)
            end
            key = (wp, lo, raw_hi, d_val, hi_edge, 0)
        end
        counts[key] = get(counts, key, 0) + 1
    end
    cells = AggCell[]
    sizehint!(cells, length(counts))
    for ((wp, lo, raw_hi, d_val, hi_edge, is_rc), cnt) in counts
        push!(
            cells,
            (
                wp = wp,
                lo = lo,
                raw_hi = raw_hi,
                d_val = d_val,
                hi_bin_edge = hi_edge,
                is_rc = is_rc,
                cnt = cnt,
            ),
        )
    end
    return cells
end

function _cells_loglik(
        dist::UnivariateDistribution,
        cells::AbstractVector{AggCell};
        r_tilt::Float64 = 0.0,
        is_truncated::Bool = false,
        wrong_order::Bool = false,
        single_censored::Bool = false,
        drop_censored::Bool = false,
        method = AnalyticalSolver(),
    )::Float64
    ll = 0.0
    # Cache PrimaryCensored object per unique wp and CDF evaluations per (wp, x)
    pc_cache = Dict{Float64, Any}()
    cdf_cache = Dict{Tuple{Float64, Float64}, Float64}()
    get_pc(wp::Float64) = if single_censored
        dist
    else
        get!(pc_cache, wp) do
            pe = abs(r_tilt) < 1.0e-12 ? Uniform(0.0, wp) : ExponentiallyTilted(0.0, wp, r_tilt)
            primary_censored(dist, pe; method = method)
        end
    end
    get_cdf(wp::Float64, x::Float64) = get!(cdf_cache, (wp, x)) do
        Float64(cdf(get_pc(wp), x))
    end

    for c in cells
        if c.is_rc == 1
            drop_censored && continue
            sv = Float64(ccdf(get_pc(c.wp), c.d_val))
            sv > 1.0e-300 || return -Inf
            ll += c.cnt * log(sv)
        elseif is_truncated
            if wrong_order
                denom = get_cdf(c.wp, c.hi_bin_edge)
                num = get_cdf(c.wp, c.raw_hi) - get_cdf(c.wp, c.lo)
            else
                hi = min(c.raw_hi, c.d_val)
                denom = get_cdf(c.wp, c.d_val)
                num = get_cdf(c.wp, hi) - get_cdf(c.wp, c.lo)
            end
            (denom > 1.0e-300 && num > 1.0e-300) || return -Inf
            ll += c.cnt * log(num / denom)
        else
            num = get_cdf(c.wp, c.raw_hi) - get_cdf(c.wp, c.lo)
            num > 1.0e-300 || return -Inf
            ll += c.cnt * log(num)
        end
    end
    return ll
end

function _dataset_loglik(
        dist::UnivariateDistribution,
        rows::AbstractVector{DelayRow};
        r_tilt::Float64 = 0.0,
        is_truncated::Bool = false,
        signed_support::Bool = false,
        wrong_order::Bool = false,
        single_censored::Bool = false,
        drop_censored::Bool = false,
        method = AnalyticalSolver(),
    )::Float64
    cells = _aggregate_rows(rows; signed_support = signed_support)
    return _cells_loglik(
        dist,
        cells;
        r_tilt = r_tilt,
        is_truncated = is_truncated,
        wrong_order = wrong_order,
        single_censored = single_censored,
        drop_censored = drop_censored,
        method = method,
    )
end

function _double_adjusted_outbreak_nll(
        ::Type{D},
        θ::Vector{Float64},
        rows::AbstractVector{DelayRow},
        r::Float64,
    )::Float64 where {D}
    dist = _make_dist(D, θ)
    groups = Dict{Tuple{Float64, Float64}, Dict{Tuple{Float64, Float64}, Int}}()
    for row in rows
        g = get!(groups, (row.p_l, row.cutoff), Dict{Tuple{Float64, Float64}, Int}())
        key = (row.s_l, row.s_u)
        g[key] = get(g, key, 0) + 1
    end
    nll = 0.0
    for ((p_l, cutoff), bin_counts) in groups
        d_val = cutoff - p_l
        m_tot = max(32, ceil(Int, 12 * d_val))
        h_tot = d_val / m_tot
        tot = 0.0
        for j in 1:m_tot
            x = (j - 0.5) * h_tot
            tot += exp(-r * x) * Float64(pdf(dist, x))
        end
        tot *= h_tot
        tot > 1.0e-300 || return Inf
        for ((s_l, s_u), cnt) in bin_counts
            a = max(0.0, s_l - p_l)
            b = min(s_u - p_l, d_val)
            b > a || return Inf
            m_b = 16
            h_b = (b - a) / m_b
            acc = 0.0
            for j in 1:m_b
                x = a + (j - 0.5) * h_b
                acc += exp(-r * x) * Float64(pdf(dist, x))
            end
            p = (acc * h_b) / tot
            p > 1.0e-300 || return Inf
            nll -= cnt * log(p)
        end
    end
    return nll
end

function _write_csv(path::AbstractString, rows::AbstractVector{DelayRow})::String
    mkpath(dirname(path))
    open(path, "w") do io
        println(io, "id,p_lower,p_upper,s_lower,s_upper,is_right_censored,obs_cutoff")
        for (i, r) in enumerate(rows)
            sl_s = isnan(r.s_l) ? "" : @sprintf("%.6f", r.s_l)
            su_s = isnan(r.s_u) ? "" : @sprintf("%.6f", r.s_u)
            cu_s = isnan(r.cutoff) ? "" : @sprintf("%.6f", r.cutoff)
            @printf(io, "%d,%.6f,%.6f,%s,%s,%d,%s\n", i, r.p_l, r.p_u, sl_s, su_s, r.is_rc, cu_s)
        end
    end
    return String(path)
end

# ---------------------------------------------------------------------------
# Dataset generators (exact continuous-time sampling)
# ---------------------------------------------------------------------------

function _sim_c1(seed::Int)
    rng = MersenneTwister(seed)
    d = LogNormal(-0.1, 0.8)
    n = 800
    s_vals = floor.(rand(rng, Uniform(0.0, 1.0), n) .+ rand(rng, d, n))
    rows = DelayRow[
        (p_l = 0.0, p_u = 1.0, s_l = s, s_u = s + 1.0, is_rc = 0, cutoff = NaN)
            for s in s_vals
    ]
    return d, rows
end

function _sim_c2(seed::Int)
    rng = MersenneTwister(seed)
    d = LogNormal(1.4, 0.5)
    n = 700
    wp_choices = (0.5, 1.0, 2.0, 4.0, 7.0)
    ws_choices = (0.5, 1.0, 3.0, 7.0)
    rows = Vector{DelayRow}(undef, n)
    for i in 1:n
        wp = wp_choices[rand(rng, 1:length(wp_choices))]
        ws = ws_choices[rand(rng, 1:length(ws_choices))]
        pl = round(rand(rng) * 10.0; digits = 3)
        s_phase = round(rand(rng) * ws; digits = 3)
        t1 = pl + rand(rng) * wp
        t2 = t1 + rand(rng, d)
        sl = s_phase + floor((t2 - s_phase) / ws) * ws
        rows[i] = (p_l = pl, p_u = pl + wp, s_l = sl, s_u = sl + ws, is_rc = 0, cutoff = NaN)
    end
    return d, rows
end

function _sim_c3(seed::Int)
    rng = MersenneTwister(seed)
    d = Gamma(2.5, 2.4)
    n = 600
    t_cut = 12.0
    rows = Vector{DelayRow}(undef, n)
    for i in 1:n
        pl = float(rand(rng, 0:11))
        t1 = pl + rand(rng)
        t2 = t1 + rand(rng, d)
        if t2 > t_cut
            rows[i] = (p_l = pl, p_u = pl + 1.0, s_l = NaN, s_u = NaN, is_rc = 1, cutoff = t_cut)
        else
            sl = floor(t2)
            rows[i] = (p_l = pl, p_u = pl + 1.0, s_l = sl, s_u = sl + 1.0, is_rc = 0, cutoff = t_cut)
        end
    end
    return d, rows
end

function _sim_c4(seed::Int)
    rng = MersenneTwister(seed)
    d = LogNormal(1.3, 0.5)
    n = 800
    r_grow = 0.22
    t_cut = 16.0
    w_s = 3.0
    pe_out = ExponentiallyTilted(0.0, t_cut, r_grow)
    rows = DelayRow[]
    sizehint!(rows, n)
    while length(rows) < n
        t1 = rand(rng, pe_out)
        t2 = t1 + rand(rng, d)
        if t2 <= t_cut
            pl = floor(t1)
            sl = floor(t2 / w_s) * w_s
            push!(
                rows,
                (p_l = pl, p_u = pl + 1.0, s_l = sl, s_u = sl + w_s, is_rc = 0, cutoff = t_cut),
            )
        end
    end
    return d, rows
end

function _sim_f1e(seed::Int)
    rng = MersenneTwister(seed)
    d = Gamma(3.0, 1.5)
    n = 600
    r_tilt = 0.25
    pe = ExponentiallyTilted(0.0, 7.0, r_tilt)
    s_vals = floor.(rand(rng, pe, n) .+ rand(rng, d, n))
    rows = DelayRow[
        (p_l = 0.0, p_u = 7.0, s_l = s, s_u = s + 1.0, is_rc = 0, cutoff = NaN)
            for s in s_vals
    ]
    return d, rows
end

function _sim_f5(seed::Int)
    rng = MersenneTwister(seed)
    d = Normal(2.5, 2.8)
    n = 800
    s_vals = floor.(rand(rng, Uniform(0.0, 1.0), n) .+ rand(rng, d, n))
    rows = DelayRow[
        (p_l = 0.0, p_u = 1.0, s_l = s, s_u = s + 1.0, is_rc = 0, cutoff = NaN)
            for s in s_vals
    ]
    return d, rows
end

# ---------------------------------------------------------------------------
# Tier 1 builder (3 strictly off-truth points; zero truth leak)
# ---------------------------------------------------------------------------

function _build_tier1(
        id::String,
        cells::AbstractVector{AggCell},
        d_a::UnivariateDistribution,
        d_b::UnivariateDistribution,
        d_c::UnivariateDistribution;
        r_tilt::Float64 = 0.0,
        is_truncated::Bool = false,
        convention_note::String,
        canonical_at_a::AbstractDict,
    )::Dict{String, Any}
    ll_a = _cells_loglik(d_a, cells; r_tilt = r_tilt, is_truncated = is_truncated)
    ll_b = _cells_loglik(d_b, cells; r_tilt = r_tilt, is_truncated = is_truncated)
    ll_c = _cells_loglik(d_c, cells; r_tilt = r_tilt, is_truncated = is_truncated)
    return Dict{String, Any}(
        "fixture_id" => id,
        "tier" => 1,
        "contains_truth" => false,
        "likelihood_convention" => convention_note,
        "binding_check" => "delta_ll_a_minus_b and delta_ll_a_minus_c within rtol <= 1e-4 (or atol <= 1e-3); absolute loglik within atol <= 1e-4 when normalising constants are retained; canonical PMF/CDF/survival at theta_a within atol <= 1e-6 (1e-4 for coarse numerical quadrature). Latent-variable MCMC and discretised approximations declare themselves and skip Tier 1.",
        "eval_points" => Dict{String, Any}(
            "theta_a" => Dict{String, Any}("family" => _family_name(typeof(d_a)), "params" => _param_dict(d_a)),
            "theta_b" => Dict{String, Any}("family" => _family_name(typeof(d_b)), "params" => _param_dict(d_b)),
            "theta_c" => Dict{String, Any}("family" => _family_name(typeof(d_c)), "params" => _param_dict(d_c)),
        ),
        "dataset_loglik" => Dict{String, Float64}(
            "ll_a" => ll_a,
            "ll_b" => ll_b,
            "ll_c" => ll_c,
            "delta_ll_a_minus_b" => ll_a - ll_b,
            "delta_ll_a_minus_c" => ll_a - ll_c,
        ),
        "canonical_checks_at_theta_a" => canonical_at_a,
    )
end

function _fit_positive_families(
        cells::AbstractVector{AggCell};
        r_tilt::Float64 = 0.0,
        is_truncated::Bool = false,
        drop_censored::Bool = false,
        start_mean::Float64 = 4.0,
        start_sd::Float64 = 2.5,
    )::Dict{String, Any}
    μ_ln = log(start_mean^2 / sqrt(start_mean^2 + start_sd^2))
    σ_ln = sqrt(log(1.0 + (start_sd / start_mean)^2))
    α_g = (start_mean / start_sd)^2
    θ_g = start_sd^2 / start_mean
    k_w = clamp(start_mean / start_sd, 0.75, 1.5)
    res = Dict{String, Any}()
    for (D, θ0) in (
            (LogNormal, Float64[μ_ln, log(σ_ln)]),
            (Gamma, Float64[log(α_g), log(θ_g)]),
            (Weibull, Float64[log(k_w), log(start_mean)]),
        )
        nll(θ) = -_cells_loglik(
            _make_dist(D, θ),
            cells;
            r_tilt = r_tilt,
            is_truncated = is_truncated,
            drop_censored = drop_censored,
        )
        res[_family_name(D)] = _fit_reference_mle(D, nll, θ0)
    end
    return res
end

function _assert_seed_within_bands(
        id::String,
        mle_ref::AbstractDict,
        d_true::UnivariateDistribution,
        bands::AbstractDict,
    )::Float64
    tr = _summary_dict(d_true)
    max_z = 0.0
    for k in ("mean", "sd", "q50", "q95")
        rel = abs(mle_ref[k] - tr[k]) / abs(tr[k])
        rel <= 0.65 * bands[k] || error(
            "Seed for $id has reference MLE too close to band edge on $k: rel=$(round(rel, digits = 4)) vs band=$(bands[k])",
        )
        z = abs(mle_ref[k] - tr[k]) / mle_ref["se"][k]
        max_z = max(max_z, z)
    end
    return max_z
end

function _neg_ctrl_entry(
        label::String,
        d_bug::UnivariateDistribution,
        ref_mle::AbstractDict,
    )::Dict{String, Any}
    return Dict{String, Any}(
        "label" => label,
        "mean" => Float64(mean(d_bug)),
        "sd" => Float64(std(d_bug)),
        "q50" => Float64(quantile(d_bug, 0.5)),
        "q95" => Float64(quantile(d_bug, 0.95)),
        "z_mean_vs_ref_mle" => (Float64(mean(d_bug)) - ref_mle["mean"]) / ref_mle["se"]["mean"],
        "z_sd_vs_ref_mle" => (Float64(std(d_bug)) - ref_mle["sd"]) / ref_mle["se"]["sd"],
    )
end

const _PRIMARY_CHECK_SPEC = Dict{String, Any}(
    "summaries_checked" => ["mean", "sd", "q50", "q95"],
    "scope" => "user_chosen_family_only",
    "mle_rtol" => 1.0e-3,
    "bayesian_median_max_se" => 1.0,
    "approx_estimator_max_se" => 1.0,
    "ci95_endpoint_summaries" => ["mean", "sd"],
    "ci95_endpoint_max_frac_of_ref_width" => 0.25,
    "ci95_width_only_summaries" => ["q50", "q95"],
    "ci95_max_width_ratio" => 3.0,
)

# ---------------------------------------------------------------------------
# Main generator and determinism verifier
# ---------------------------------------------------------------------------

"""
    generate_delay_fixtures(fixtures_root::AbstractString; write_checksums = true) -> String

Generate the deterministic static `delay-distribution` fixtures (`C1`–`C4`,
`F1e`, `F5`) using `CensoredDistributions.jl` into `fixtures_root/data/` and
`fixtures_root/reference/`, and optionally refresh `fixtures_root/SHA256SUMS`.

# Arguments
- `fixtures_root::AbstractString`: Target fixtures directory (typically
  `skills/delay-distribution/assets/fixtures`).
- `write_checksums::Bool = true`: Whether to write `SHA256SUMS` after
  generating the fixture files.

# Returns
- `String`: Path to `fixtures_root`.

# Examples
```julia
mktempdir() do dir
    EpiAwareSkills.DelayDistributionFixtures.generate_delay_fixtures(dir)
    isempty(verify_sha256sums(joinpath(dir, "SHA256SUMS")))
end
```
"""
function generate_delay_fixtures(
        fixtures_root::AbstractString;
        write_checksums::Bool = true,
    )::String
    data_dir = joinpath(fixtures_root, "data")
    t1_dir = joinpath(fixtures_root, "reference", "tier1")
    t2_dir = joinpath(fixtures_root, "reference", "tier2")
    mkpath(data_dir)
    mkpath(t1_dir)
    mkpath(t2_dir)

    manifest_entries = Dict{String, Any}[]

    # C1: Daily symmetric DIC (short skewed)
    let id = "C1_dic_daily_short", seed = 201
        d_true, rows = _sim_c1(seed)
        cells = _aggregate_rows(rows)
        _write_csv(joinpath(data_dir, "$id.csv"), rows)
        push!(
            manifest_entries,
            Dict{String, Any}(
                "id" => id,
                "tier_group" => "core",
                "trigger" => "mandatory_baseline",
                "file" => "data/$id.csv",
                "n_records" => length(rows),
                "ascertainment" => "complete",
                "support" => "positive",
                "primary_window" => "regular_1.0",
                "secondary_window" => "regular_1.0",
                "s_upper_convention" => "raw_unclipped",
                "primary_event_distribution" => "uniform",
                "tier1_reference" => "reference/tier1/$id.json",
                "tier2_reference" => "reference/tier2/$id.json",
            ),
        )
        d_a, d_b, d_c = LogNormal(0.3, 0.65), LogNormal(-0.4, 0.95), LogNormal(0.7, 0.5)
        da_obs = double_interval_censored(d_a; primary_event = Uniform(0.0, 1.0), interval = 1.0)
        t1 = _build_tier1(
            id,
            cells,
            d_a,
            d_b,
            d_c;
            convention_note = "Exact continuous-time DIC P(S_L - P_L <= U + X < S_U - P_L) with U ~ Uniform(0, P_U - P_L).",
            canonical_at_a = Dict{String, Any}(
                "s_grid" => collect(0.0:1.0:8.0),
                "pmf" => Float64[pdf(da_obs, s) for s in 0.0:1.0:8.0],
            ),
        )
        _save_json(joinpath(t1_dir, "$id.json"), t1)

        fams = _fit_positive_families(cells; start_mean = 1.3, start_sd = 1.2)
        bands = Dict{String, Float64}("mean" => 0.12, "sd" => 0.2, "q50" => 0.12, "q95" => 0.18)
        max_z = _assert_seed_within_bands(id, fams["LogNormal"], d_true, bands)

        θ0 = _to_unconstrained(d_true)
        d_sc = _make_dist(
            LogNormal,
            _nelder_mead(
                θ -> -_cells_loglik(_make_dist(LogNormal, θ), cells; single_censored = true),
                θ0,
            )[1],
        )
        obs_s = Float64[r.s_l - r.p_l for r in rows]
        d_m05 = _make_dist(
            LogNormal,
            _nelder_mead(θ -> -sum(logpdf(_make_dist(LogNormal, θ), s + 0.5) for s in obs_s), θ0)[1],
        )
        d_cl = _make_dist(
            LogNormal,
            _nelder_mead(
                θ -> -sum(logpdf(_make_dist(LogNormal, θ), s == 0.0 ? 0.5 : s) for s in obs_s),
                θ0,
            )[1],
        )
        d_dr = _make_dist(
            LogNormal,
            _nelder_mead(
                θ -> -sum(logpdf(_make_dist(LogNormal, θ), s) for s in obs_s if s > 0.0),
                θ0,
            )[1],
        )
        _save_json(
            joinpath(t2_dir, "$id.json"),
            Dict{String, Any}(
                "fixture_id" => id,
                "seed" => seed,
                "seed_max_z_vs_truth" => max_z,
                "true_dgp" => Dict{String, Any}(
                    "family" => "LogNormal",
                    "params" => _param_dict(d_true),
                    "summary" => _summary_dict(d_true),
                ),
                "reference_mle_by_family" => fams,
                "primary_check" => _PRIMARY_CHECK_SPEC,
                "secondary_truth_bands_rel" => bands,
                "negative_controls" => [
                    _neg_ctrl_entry("single_censored_ignores_primary", d_sc, fams["LogNormal"]),
                    _neg_ctrl_entry("midpoint_plus_0.5_continuous", d_m05, fams["LogNormal"]),
                    _neg_ctrl_entry("naive_clamp_zero_to_0.5", d_cl, fams["LogNormal"]),
                    _neg_ctrl_entry("naive_drop_zeros", d_dr, fams["LogNormal"]),
                ],
            ),
        )
    end

    # C2: Mixed unequal / calendar-misaligned / overlapping windows
    let id = "C2_dic_mixed_windows", seed = 210
        d_true, rows = _sim_c2(seed)
        cells = _aggregate_rows(rows)
        _write_csv(joinpath(data_dir, "$id.csv"), rows)
        n_overlap = count(r -> r.s_l < r.p_u, rows)
        push!(
            manifest_entries,
            Dict{String, Any}(
                "id" => id,
                "tier_group" => "core",
                "trigger" => "unequal_overlapping_or_variable_windows",
                "file" => "data/$id.csv",
                "n_records" => length(rows),
                "n_overlapping_windows" => n_overlap,
                "ascertainment" => "complete",
                "support" => "positive",
                "primary_window" => "variable_0.5_to_7.0",
                "secondary_window" => "variable_0.5_to_7.0",
                "s_upper_convention" => "raw_unclipped",
                "primary_event_distribution" => "uniform",
                "tier1_reference" => "reference/tier1/$id.json",
                "tier2_reference" => "reference/tier2/$id.json",
            ),
        )
        d_a, d_b, d_c = LogNormal(1.1, 0.65), LogNormal(1.7, 0.4), LogNormal(1.2, 0.85)
        canon_recs = [
            Dict{String, Float64}(
                "p_lower" => 0.0,
                "p_upper" => 7.0,
                "s_lower" => 3.0,
                "s_upper" => 4.0,
                "prob" => exp(
                    _dataset_loglik(
                        d_a,
                        DelayRow[(p_l = 0.0, p_u = 7.0, s_l = 3.0, s_u = 4.0, is_rc = 0, cutoff = NaN)],
                    ),
                ),
            ),
            Dict{String, Float64}(
                "p_lower" => 0.0,
                "p_upper" => 1.0,
                "s_lower" => 0.0,
                "s_upper" => 7.0,
                "prob" => exp(
                    _dataset_loglik(
                        d_a,
                        DelayRow[(p_l = 0.0, p_u = 1.0, s_l = 0.0, s_u = 7.0, is_rc = 0, cutoff = NaN)],
                    ),
                ),
            ),
            Dict{String, Float64}(
                "p_lower" => 1.0,
                "p_upper" => 5.0,
                "s_lower" => 1.5,
                "s_upper" => 4.5,
                "prob" => exp(
                    _dataset_loglik(
                        d_a,
                        DelayRow[(p_l = 1.0, p_u = 5.0, s_l = 1.5, s_u = 4.5, is_rc = 0, cutoff = NaN)],
                    ),
                ),
            ),
        ]
        t1 = _build_tier1(
            id,
            cells,
            d_a,
            d_b,
            d_c;
            convention_note = "Exact continuous-time DIC F_S(max(0, S_U - P_L)) - F_S(max(0, S_L - P_L)) with U ~ Uniform(0, P_U - P_L); handles overlapping windows S_L < P_U automatically.",
            canonical_at_a = Dict{String, Any}("records" => canon_recs),
        )
        _save_json(joinpath(t1_dir, "$id.json"), t1)

        fams = _fit_positive_families(cells; start_mean = 4.6, start_sd = 2.5)
        bands = Dict{String, Float64}("mean" => 0.09, "sd" => 0.16, "q50" => 0.1, "q95" => 0.14)
        max_z = _assert_seed_within_bands(id, fams["LogNormal"], d_true, bands)

        θ0 = _to_unconstrained(d_true)
        d_sc = _make_dist(
            LogNormal,
            _nelder_mead(
                θ -> -_cells_loglik(_make_dist(LogNormal, θ), cells; single_censored = true),
                θ0,
            )[1],
        )
        x_mid = Float64[max(0.25, 0.5 * (r.s_l + r.s_u) - 0.5 * (r.p_l + r.p_u)) for r in rows]
        d_mid = _make_dist(
            LogNormal,
            _nelder_mead(θ -> -sum(logpdf(_make_dist(LogNormal, θ), x) for x in x_mid), θ0)[1],
        )
        _save_json(
            joinpath(t2_dir, "$id.json"),
            Dict{String, Any}(
                "fixture_id" => id,
                "seed" => seed,
                "seed_max_z_vs_truth" => max_z,
                "true_dgp" => Dict{String, Any}(
                    "family" => "LogNormal",
                    "params" => _param_dict(d_true),
                    "summary" => _summary_dict(d_true),
                ),
                "reference_mle_by_family" => fams,
                "primary_check" => _PRIMARY_CHECK_SPEC,
                "secondary_truth_bands_rel" => bands,
                "negative_controls" => [
                    _neg_ctrl_entry("single_censored_ignores_primary", d_sc, fams["LogNormal"]),
                    _neg_ctrl_entry("midpoint_clamped_at_0.25", d_mid, fams["LogNormal"]),
                ],
            ),
        )
    end

    # C3: Primary-ascertained right-censored DIC cohort
    let id = "C3_rcens_dic", seed = 203
        d_true, rows = _sim_c3(seed)
        cells = _aggregate_rows(rows)
        _write_csv(joinpath(data_dir, "$id.csv"), rows)
        n_rc = count(r -> r.is_rc == 1, rows)
        push!(
            manifest_entries,
            Dict{String, Any}(
                "id" => id,
                "tier_group" => "core",
                "trigger" => "primary_ascertained_right_censored",
                "file" => "data/$id.csv",
                "n_records" => length(rows),
                "n_right_censored" => n_rc,
                "ascertainment" => "primary",
                "obs_cutoff" => 12.0,
                "support" => "positive",
                "primary_window" => "regular_1.0",
                "secondary_window" => "regular_1.0",
                "s_upper_convention" => "raw_unclipped",
                "primary_event_distribution" => "uniform",
                "tier1_reference" => "reference/tier1/$id.json",
                "tier2_reference" => "reference/tier2/$id.json",
            ),
        )
        d_a, d_b, d_c = Gamma(2.0, 2.0), Gamma(3.5, 2.0), Gamma(2.0, 3.2)
        pc_a = primary_censored(d_a, Uniform(0.0, 1.0))
        fups = [1.0, 3.0, 6.0, 9.0, 12.0]
        t1 = _build_tier1(
            id,
            cells,
            d_a,
            d_b,
            d_c;
            convention_note = "Primary-ascertained cohort: observed records contribute F_S(S_U - P_L) - F_S(S_L - P_L) (no truncation division); right-censored records contribute survival probability ccdf(primary_censored(dist, Uniform(0, w_P)), obs_cutoff - P_L).",
            canonical_at_a = Dict{String, Any}(
                "follow_up_T_minus_PL" => fups,
                "survival_ccdf" => Float64[ccdf(pc_a, f) for f in fups],
            ),
        )
        _save_json(joinpath(t1_dir, "$id.json"), t1)

        fams = _fit_positive_families(cells; start_mean = 6.0, start_sd = 3.8)
        fams_drop_trunc = _fit_positive_families(
            cells;
            is_truncated = true,
            drop_censored = true,
            start_mean = 6.0,
            start_sd = 3.8,
        )
        bands = Dict{String, Float64}("mean" => 0.09, "sd" => 0.16, "q50" => 0.1, "q95" => 0.13)
        max_z = _assert_seed_within_bands(id, fams["Gamma"], d_true, bands)

        θ0 = _to_unconstrained(d_true)
        d_drop = _make_dist(
            Gamma,
            _nelder_mead(
                θ -> -_cells_loglik(_make_dist(Gamma, θ), cells; drop_censored = true),
                θ0,
            )[1],
        )
        d_sc = _make_dist(
            Gamma,
            _nelder_mead(
                θ -> -_cells_loglik(_make_dist(Gamma, θ), cells; single_censored = true),
                θ0,
            )[1],
        )
        _save_json(
            joinpath(t2_dir, "$id.json"),
            Dict{String, Any}(
                "fixture_id" => id,
                "seed" => seed,
                "seed_max_z_vs_truth" => max_z,
                "true_dgp" => Dict{String, Any}(
                    "family" => "Gamma",
                    "params" => _param_dict(d_true),
                    "summary" => _summary_dict(d_true),
                ),
                "reference_mle_by_family" => fams,
                "alternative_valid_formulations" => Dict{String, Any}(
                    "drop_censored_then_right_truncate" => Dict{String, Any}(
                        "status" => "valid_but_inefficient",
                        "note" => "Conditioning observed records on t_2 <= T recovers the right distribution without bias, but discards censored follow-up and inflates SE by ~3-4x.",
                        "reference_mle_by_family" => fams_drop_trunc,
                    ),
                ),
                "primary_check" => _PRIMARY_CHECK_SPEC,
                "secondary_truth_bands_rel" => bands,
                "negative_controls" => [
                    _neg_ctrl_entry("drop_right_censored_no_truncation", d_drop, fams["Gamma"]),
                    _neg_ctrl_entry("single_censored_with_rc", d_sc, fams["Gamma"]),
                ],
            ),
        )
    end

    # C4: Growing outbreak + right truncation + partial final bin
    let id = "C4_outbreak_trunc_partial", seed = 205
        d_true, rows = _sim_c4(seed)
        cells = _aggregate_rows(rows)
        _write_csv(joinpath(data_dir, "$id.csv"), rows)
        n_partial = count(r -> r.s_u > r.cutoff, rows)
        push!(
            manifest_entries,
            Dict{String, Any}(
                "id" => id,
                "tier_group" => "core",
                "trigger" => "right_truncated_or_growing_outbreak",
                "file" => "data/$id.csv",
                "n_records" => length(rows),
                "n_partial_final_bin_records" => n_partial,
                "ascertainment" => "secondary",
                "obs_cutoff" => 16.0,
                "epidemic_start" => 0.0,
                "growth_rate_r" => 0.22,
                "support" => "positive",
                "primary_window" => "regular_1.0",
                "secondary_window" => "calendar_3.0",
                "s_upper_convention" => "raw_unclipped_must_clip_to_obs_cutoff",
                "primary_event_distribution" => "exponentially_tilted_r_0.22_or_uniform_approx",
                "tested_path" => "forward_conditioning_with_right_truncation",
                "tier1_reference" => "reference/tier1/$id.json",
                "tier2_reference" => "reference/tier2/$id.json",
            ),
        )
        d_a, d_b, d_c = LogNormal(1.0, 0.65), LogNormal(1.6, 0.4), LogNormal(1.1, 0.8)
        da_p = double_interval_censored(
            d_a;
            primary_event = Uniform(0.0, 1.0),
            upper = 10.0,
            interval = 3.0,
        )
        t1 = _build_tier1(
            id,
            cells,
            d_a,
            d_b,
            d_c;
            r_tilt = 0.0,
            is_truncated = true,
            convention_note = "Forward DIC + right truncation with Uniform(0, 1) primary event (within 0.06 LL of exact ExpTilted(0,1,0.22)). Truncation MUST precede secondary censoring: numerator = F_S(min(s_upper, obs_cutoff) - p_lower) - F_S(max(0, s_lower - p_lower)), denominator = F_S(obs_cutoff - p_lower). Raw s_upper in CSV exceeds obs_cutoff on partial final bins and must be clipped.",
            canonical_at_a = Dict{String, Any}(
                "partial_bin_D10_wS3" => Dict{String, Any}(
                    "s_grid" => [0.0, 3.0, 6.0, 9.0],
                    "pmf" => Float64[pdf(da_p, s) for s in (0.0, 3.0, 6.0, 9.0)],
                ),
            ),
        )
        t1["dataset_loglik_tilted_r_0.22"] = Dict{String, Float64}(
            "ll_a" => _cells_loglik(d_a, cells; r_tilt = 0.22, is_truncated = true),
            "ll_b" => _cells_loglik(d_b, cells; r_tilt = 0.22, is_truncated = true),
            "ll_c" => _cells_loglik(d_c, cells; r_tilt = 0.22, is_truncated = true),
        )
        _save_json(joinpath(t1_dir, "$id.json"), t1)

        fams_unif = _fit_positive_families(
            cells;
            r_tilt = 0.0,
            is_truncated = true,
            start_mean = 4.2,
            start_sd = 2.2,
        )
        fams_tilt = _fit_positive_families(
            cells;
            r_tilt = 0.22,
            is_truncated = true,
            start_mean = 4.2,
            start_sd = 2.2,
        )
        bands = Dict{String, Float64}("mean" => 0.12, "sd" => 0.24, "q50" => 0.12, "q95" => 0.22)
        max_z = _assert_seed_within_bands(id, fams_unif["LogNormal"], d_true, bands)

        θ0 = _to_unconstrained(d_true)
        d_wr = _make_dist(
            LogNormal,
            _nelder_mead(
                θ -> -_cells_loglik(
                    _make_dist(LogNormal, θ),
                    cells;
                    is_truncated = true,
                    wrong_order = true,
                ),
                θ0,
            )[1],
        )
        d_notr = _make_dist(
            LogNormal,
            _nelder_mead(
                θ -> -_cells_loglik(_make_dist(LogNormal, θ), cells; is_truncated = false),
                θ0,
            )[1],
        )
        d_sc = _make_dist(
            LogNormal,
            _nelder_mead(
                θ -> -_cells_loglik(
                    _make_dist(LogNormal, θ),
                    cells;
                    is_truncated = true,
                    single_censored = true,
                ),
                θ0,
            )[1],
        )
        d_dbl = _make_dist(
            LogNormal,
            _nelder_mead(θ -> _double_adjusted_outbreak_nll(LogNormal, θ, rows, 0.22), θ0)[1],
        )
        _save_json(
            joinpath(t2_dir, "$id.json"),
            Dict{String, Any}(
                "fixture_id" => id,
                "seed" => seed,
                "seed_max_z_vs_truth" => max_z,
                "true_dgp" => Dict{String, Any}(
                    "family" => "LogNormal",
                    "params" => _param_dict(d_true),
                    "summary" => _summary_dict(d_true),
                    "growth_rate_r" => 0.22,
                    "obs_cutoff" => 16.0,
                    "epidemic_start" => 0.0,
                ),
                "reference_mle_by_family" => fams_unif,
                "alternative_valid_formulations" => Dict{String, Any}(
                    "forward_dic_trunc_exponentially_tilted_daily" => Dict{String, Any}(
                        "status" => "valid_exact",
                        "note" => "Exact within-day exponential tilting r=0.22; differs by < 0.06 SE from Uniform(0,1) primary on daily windows.",
                        "reference_mle_by_family" => fams_tilt,
                    ),
                ),
                "primary_check" => _PRIMARY_CHECK_SPEC,
                "secondary_truth_bands_rel" => bands,
                "negative_controls" => [
                    _neg_ctrl_entry(
                        "wrong_order_interval_censored_before_truncated",
                        d_wr,
                        fams_unif["LogNormal"],
                    ),
                    _neg_ctrl_entry(
                        "dic_only_omits_right_truncation",
                        d_notr,
                        fams_unif["LogNormal"],
                    ),
                    _neg_ctrl_entry(
                        "single_censored_with_truncation",
                        d_sc,
                        fams_unif["LogNormal"],
                    ),
                    _neg_ctrl_entry(
                        "double_adjusted_truncation_plus_backward_exp_minus_rx",
                        d_dbl,
                        fams_unif["LogNormal"],
                    ),
                ],
            ),
        )
    end

    # F1e (optional): Non-uniform primary in wide window
    let id = "F1e_dic_tilted_primary", seed = 206
        d_true, rows = _sim_f1e(seed)
        cells = _aggregate_rows(rows)
        _write_csv(joinpath(data_dir, "$id.csv"), rows)
        push!(
            manifest_entries,
            Dict{String, Any}(
                "id" => id,
                "tier_group" => "optional_regime_triggered",
                "trigger" => "wide_primary_window_under_rapid_growth",
                "file" => "data/$id.csv",
                "n_records" => length(rows),
                "ascertainment" => "complete",
                "growth_rate_r" => 0.25,
                "support" => "positive",
                "primary_window" => "regular_7.0",
                "secondary_window" => "regular_1.0",
                "s_upper_convention" => "raw_unclipped",
                "primary_event_distribution" => "exponentially_tilted_r_0.25",
                "tier1_reference" => "reference/tier1/$id.json",
                "tier2_reference" => "reference/tier2/$id.json",
            ),
        )
        d_a, d_b, d_c = Gamma(2.2, 1.8), Gamma(4.0, 1.4), Gamma(2.5, 2.2)
        pe_t = ExponentiallyTilted(0.0, 7.0, 0.25)
        da_obs = double_interval_censored(d_a; primary_event = pe_t, interval = 1.0)
        t1 = _build_tier1(
            id,
            cells,
            d_a,
            d_b,
            d_c;
            r_tilt = 0.25,
            convention_note = "Exact continuous-time DIC with ExponentiallyTilted(0, 7, r=0.25) primary event density f_P(u) proportional to exp(0.25 * u) on [0, 7].",
            canonical_at_a = Dict{String, Any}(
                "s_grid" => collect(0.0:1.0:12.0),
                "pmf" => Float64[pdf(da_obs, s) for s in 0.0:1.0:12.0],
            ),
        )
        _save_json(joinpath(t1_dir, "$id.json"), t1)

        fams = _fit_positive_families(cells; r_tilt = 0.25, start_mean = 4.5, start_sd = 2.6)
        bands = Dict{String, Float64}("mean" => 0.1, "sd" => 0.18, "q50" => 0.12, "q95" => 0.14)
        max_z = _assert_seed_within_bands(id, fams["Gamma"], d_true, bands)

        θ0 = _to_unconstrained(d_true)
        d_unif = _make_dist(
            Gamma,
            _nelder_mead(θ -> -_cells_loglik(_make_dist(Gamma, θ), cells; r_tilt = 0.0), θ0)[1],
        )
        _save_json(
            joinpath(t2_dir, "$id.json"),
            Dict{String, Any}(
                "fixture_id" => id,
                "seed" => seed,
                "seed_max_z_vs_truth" => max_z,
                "true_dgp" => Dict{String, Any}(
                    "family" => "Gamma",
                    "params" => _param_dict(d_true),
                    "summary" => _summary_dict(d_true),
                    "growth_rate_r" => 0.25,
                ),
                "reference_mle_by_family" => fams,
                "primary_check" => _PRIMARY_CHECK_SPEC,
                "secondary_truth_bands_rel" => bands,
                "negative_controls" => [
                    _neg_ctrl_entry("uniform_primary_ignores_tilt", d_unif, fams["Gamma"]),
                ],
            ),
        )
    end

    # F5 (optional): Signed-support serial interval
    let id = "F5_serial_interval_signed", seed = 207
        d_true, rows = _sim_f5(seed)
        cells = _aggregate_rows(rows; signed_support = true)
        _write_csv(joinpath(data_dir, "$id.csv"), rows)
        n_neg = count(r -> r.s_l < r.p_l, rows)
        push!(
            manifest_entries,
            Dict{String, Any}(
                "id" => id,
                "tier_group" => "optional_regime_triggered",
                "trigger" => "signed_serial_interval_with_negative_values",
                "file" => "data/$id.csv",
                "n_records" => length(rows),
                "n_negative_observed_delays" => n_neg,
                "ascertainment" => "complete",
                "support" => "signed_real",
                "primary_window" => "regular_1.0",
                "secondary_window" => "regular_1.0",
                "s_upper_convention" => "raw_unclipped",
                "primary_event_distribution" => "uniform",
                "tier1_reference" => "reference/tier1/$id.json",
                "tier2_reference" => "reference/tier2/$id.json",
            ),
        )
        d_a, d_b, d_c = Normal(1.8, 3.2), Normal(3.3, 2.4), Normal(2.0, 2.0)
        da_obs = double_interval_censored(d_a; primary_event = Uniform(0.0, 1.0), interval = 1.0)
        s_grid = collect(-6.0:1.0:10.0)
        t1 = _build_tier1(
            id,
            cells,
            d_a,
            d_b,
            d_c;
            convention_note = "Signed-support continuous-time DIC F_S(S_U - P_L) - F_S(S_L - P_L) without clamping negative differences at 0; U ~ Uniform(0, 1).",
            canonical_at_a = Dict{String, Any}(
                "s_grid" => s_grid,
                "pmf" => Float64[pdf(da_obs, s) for s in s_grid],
            ),
        )
        _save_json(joinpath(t1_dir, "$id.json"), t1)

        nll_n(θ) = -_cells_loglik(_make_dist(Normal, θ), cells)
        fam_n = Dict{String, Any}("Normal" => _fit_reference_mle(Normal, nll_n, Float64[2.5, log(2.8)]))
        bands = Dict{String, Float64}("mean" => 0.12, "sd" => 0.1, "q50" => 0.12, "q95" => 0.1)
        max_z = _assert_seed_within_bands(id, fam_n["Normal"], d_true, bands)

        θ0 = _to_unconstrained(d_true)
        d_sc = _make_dist(
            Normal,
            _nelder_mead(
                θ -> -_cells_loglik(_make_dist(Normal, θ), cells; single_censored = true),
                θ0,
            )[1],
        )
        obs_s = Float64[r.s_l - r.p_l for r in rows]
        x_drop = filter(>=(0.0), obs_s)
        x_cl = max.(0.0, obs_s)
        d_drop = Normal(mean(x_drop), std(x_drop))
        d_cl = Normal(mean(x_cl), std(x_cl))
        _save_json(
            joinpath(t2_dir, "$id.json"),
            Dict{String, Any}(
                "fixture_id" => id,
                "seed" => seed,
                "seed_max_z_vs_truth" => max_z,
                "true_dgp" => Dict{String, Any}(
                    "family" => "Normal",
                    "params" => _param_dict(d_true),
                    "summary" => _summary_dict(d_true),
                ),
                "reference_mle_by_family" => fam_n,
                "primary_check" => _PRIMARY_CHECK_SPEC,
                "secondary_truth_bands_rel" => bands,
                "negative_controls" => [
                    _neg_ctrl_entry("single_censored_ignores_primary", d_sc, fam_n["Normal"]),
                    _neg_ctrl_entry("drop_negative_serial_intervals", d_drop, fam_n["Normal"]),
                    _neg_ctrl_entry("clamp_negative_to_zero", d_cl, fam_n["Normal"]),
                ],
            ),
        )
    end

    # Observable manifest (zero ground truth)
    _save_json(
        joinpath(data_dir, "manifest.json"),
        Dict{String, Any}(
            "schema_version" => "1.0",
            "generator" => "CensoredDistributions.jl v0.2.22",
            "csv_columns" => [
                "id",
                "p_lower",
                "p_upper",
                "s_lower",
                "s_upper",
                "is_right_censored",
                "obs_cutoff",
            ],
            "s_upper_rule" => "CSV files always store the raw unclipped reporting bin upper bound s_upper. For right-truncated fixtures (ascertainment == 'secondary'), users must clip the secondary interval upper bound to min(s_upper, obs_cutoff) before computing bin probability.",
            "continuous_time_note" => "Users fitting exact continuous-time survival or right-truncated models with zero censoring width should treat interval widths w_P, w_S -> 0.",
            "fixtures" => manifest_entries,
        ),
    )

    if write_checksums
        parentmodule(@__MODULE__).write_sha256sums(fixtures_root)
    end
    return String(fixtures_root)
end

function _collect_generated_files(fixtures_root::AbstractString)::Vector{String}
    rels = String[]
    for sub in ("data", "reference")
        base = joinpath(fixtures_root, sub)
        isdir(base) || continue
        for (root, _, files) in walkdir(base)
            for f in files
                push!(rels, replace(relpath(joinpath(root, f), fixtures_root), '\\' => '/'))
            end
        end
    end
    sort!(rels)
    return rels
end

function verify_delay_fixtures(fixtures_root::AbstractString)::Bool
    tmp = mktempdir()
    try
        generate_delay_fixtures(tmp; write_checksums = false)
        expected_files = _collect_generated_files(tmp)
        actual_files = _collect_generated_files(fixtures_root)
        expected_files == actual_files || error(
            "Fixture file list mismatch: expected=$expected_files, actual=$actual_files",
        )
        for rel in expected_files
            p_exp = joinpath(tmp, rel)
            p_act = joinpath(fixtures_root, rel)
            isfile(p_act) || error("Missing fixture file: $rel")
            read(p_exp) == read(p_act) || error("Fixture file drift detected in $rel")
        end
    finally
        rm(tmp; recursive = true, force = true)
    end
    errs = parentmodule(@__MODULE__).verify_sha256sums(joinpath(fixtures_root, "SHA256SUMS"))
    isempty(errs) || error("SHA256SUMS check failed: $(join(errs, "; "))")
    return true
end

function verify_analytical_vs_quadgk()::Float64
    max_err = 0.0
    for (d, pe, upper, interval, grid) in (
            (LogNormal(0.3, 0.65), Uniform(0.0, 1.0), nothing, 1.0, collect(0.0:1.0:8.0)),
            (LogNormal(1.0, 0.65), Uniform(0.0, 1.0), 10.0, 3.0, [0.0, 3.0, 6.0, 9.0]),
            (
                Gamma(2.2, 1.8),
                ExponentiallyTilted(0.0, 7.0, 0.25),
                nothing,
                1.0,
                collect(0.0:1.0:10.0),
            ),
            (Normal(1.8, 3.2), Uniform(0.0, 1.0), nothing, 1.0, collect(-6.0:1.0:10.0)),
        )
        da = double_interval_censored(
            d;
            primary_event = pe,
            upper = upper,
            interval = interval,
            method = AnalyticalSolver(),
        )
        dn = double_interval_censored(
            d;
            primary_event = pe,
            upper = upper,
            interval = interval,
            method = NumericSolver(QuadGKJL()),
        )
        for s in grid
            max_err = max(max_err, abs(Float64(pdf(da, s)) - Float64(pdf(dn, s))))
        end
    end
    pca = primary_censored(Gamma(2.0, 2.0), Uniform(0.0, 1.0); method = AnalyticalSolver())
    pcn = primary_censored(
        Gamma(2.0, 2.0),
        Uniform(0.0, 1.0);
        method = NumericSolver(QuadGKJL()),
    )
    for f in (1.0, 3.0, 6.0, 9.0, 12.0)
        max_err = max(max_err, abs(Float64(ccdf(pca, f)) - Float64(ccdf(pcn, f))))
    end
    return max_err
end

function audit_fixture_contracts(
        fixtures_root::AbstractString;
        skill_dir::Union{Nothing, AbstractString} = nothing,
    )::Vector{String}
    errors = String[]
    manifest = JSON.parse(read(joinpath(fixtures_root, "data", "manifest.json"), String))
    length(manifest["fixtures"]) == 6 || push!(errors, "Expected 6 fixtures in manifest")
    occursin("raw unclipped", lowercase(String(manifest["s_upper_rule"]))) ||
        push!(errors, "Manifest missing raw unclipped s_upper rule")

    truth_tokens = String[]
    for id in FIXTURE_IDS
        t1 = JSON.parse(read(joinpath(fixtures_root, "reference", "tier1", "$id.json"), String))
        t2 = JSON.parse(read(joinpath(fixtures_root, "reference", "tier2", "$id.json"), String))
        t1["contains_truth"] == false || push!(errors, "$id tier1 contains_truth must be false")
        !haskey(t1, "true_dgp") || push!(errors, "$id tier1 leaks true_dgp")
        abs(Float64(t1["dataset_loglik"]["delta_ll_a_minus_b"])) > 1.0 ||
            push!(errors, "$id tier1 delta_ll_a_minus_b too small")
        abs(Float64(t1["dataset_loglik"]["delta_ll_a_minus_c"])) > 1.0 ||
            push!(errors, "$id tier1 delta_ll_a_minus_c too small")

        true_params = t2["true_dgp"]["params"]
        for pt_key in ("theta_a", "theta_b", "theta_c")
            t1["eval_points"][pt_key]["params"] != true_params ||
                push!(errors, "$id tier1 $pt_key equals true_dgp params")
        end

        fams = t2["reference_mle_by_family"]
        expected_fams = id == "F5_serial_interval_signed" ? ("Normal",) : ("LogNormal", "Gamma", "Weibull")
        for fam in expected_fams
            if !haskey(fams, fam)
                push!(errors, "$id missing reference MLE for family $fam")
            else
                Float64(fams[fam]["se"]["mean"]) > 0.0 || push!(errors, "$id $fam mean SE <= 0")
                Float64(fams[fam]["se"]["sd"]) > 0.0 || push!(errors, "$id $fam sd SE <= 0")
            end
        end

        # Verify ref MLE ± k*SE sits strictly inside secondary truth bands
        true_fam = String(t2["true_dgp"]["family"])
        ref = fams[true_fam]
        tr = t2["true_dgp"]["summary"]
        bands = t2["secondary_truth_bands_rel"]
        k_se = Float64(t2["primary_check"]["bayesian_median_max_se"])
        for k in ("mean", "sd", "q50", "q95")
            ref_v = Float64(ref[k])
            se_v = Float64(ref["se"][k])
            tr_v = Float64(tr[k])
            worst = max(abs(ref_v + k_se * se_v - tr_v), abs(ref_v - k_se * se_v - tr_v)) / abs(tr_v)
            worst <= Float64(bands[k]) || push!(
                errors,
                "$id ref MLE ± $(k_se)*SE exceeds secondary truth band on $k ($worst > $(bands[k]))",
            )
            tok = @sprintf("%.3f", tr_v)
            if !endswith(tok, ".000") && !endswith(tok, ".500")
                push!(truth_tokens, tok)
            end
        end

        ncs = t2["negative_controls"]
        isempty(ncs) && push!(errors, "$id missing negative_controls")
        for nc in ncs
            z = max(abs(Float64(nc["z_mean_vs_ref_mle"])), abs(Float64(nc["z_sd_vs_ref_mle"])))
            z >= 2.0 || push!(errors, "$id negative control $(nc["label"]) z=$z < 2.0")
        end
    end

    # Automated truth-leak scan outside reference/tier2/
    if skill_dir !== nothing
        scan_files = String[
            joinpath(skill_dir, "SKILL.md"),
            joinpath(fixtures_root, "README.md"),
            joinpath(fixtures_root, "data", "manifest.json"),
        ]
        refs_dir = joinpath(skill_dir, "references")
        if isdir(refs_dir)
            for f in sort(readdir(refs_dir))
                endswith(f, ".md") && push!(scan_files, joinpath(refs_dir, f))
            end
        end
        t1_dir = joinpath(fixtures_root, "reference", "tier1")
        if isdir(t1_dir)
            for f in sort(readdir(t1_dir))
                endswith(f, ".json") && push!(scan_files, joinpath(t1_dir, f))
            end
        end
        for sf in scan_files
            isfile(sf) || continue
            txt = read(sf, String)
            for tok in unique(truth_tokens)
                if occursin(Regex("(?<![0-9])$tok(?![0-9])"), txt)
                    push!(errors, "Potential truth summary leak '$tok' in $sf")
                end
            end
        end

        # Verify SKILL.md embeds the exact SHA-256 digest of assets/fixtures/SHA256SUMS
        sums_path = joinpath(fixtures_root, "SHA256SUMS")
        sums_digest = bytes2hex(sha256(read(sums_path)))
        skill_txt = read(joinpath(skill_dir, "SKILL.md"), String)
        occursin(sums_digest, skill_txt) ||
            push!(errors, "SKILL.md missing current SHA256SUMS digest ($sums_digest)")
    end

    c3 = JSON.parse(read(joinpath(fixtures_root, "reference", "tier2", "C3_rcens_dic.json"), String))
    if !haskey(c3["alternative_valid_formulations"], "drop_censored_then_right_truncate") ||
            c3["alternative_valid_formulations"]["drop_censored_then_right_truncate"]["status"] !=
            "valid_but_inefficient"
        push!(errors, "C3 missing valid_but_inefficient drop_censored_then_right_truncate reference")
    end

    c4_lines = readlines(joinpath(fixtures_root, "data", "C4_outbreak_trunc_partial.csv"))
    has_unclipped = any(
        line -> begin
            parts = split(line, ',')
            length(parts) == 7 &&
                parts[1] != "id" &&
                parse(Float64, parts[5]) > parse(Float64, parts[7])
        end,
        c4_lines,
    )
    has_unclipped || push!(errors, "C4 CSV missing raw unclipped partial-bin s_upper > obs_cutoff")
    return errors
end

end
