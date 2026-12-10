# Maintainer-only Bayesian NUTS calibration script for `delay-distribution`
# Tier 2 tolerances across all six committed fixtures (`C1`–`C4`, `F1e`, `F5`).
# Not executed during `Pkg.test()` / CI.
#
# Usage (from repository root):
#   julia --project=dev/calibration -e 'using Pkg; Pkg.instantiate()'
#   julia --project=dev/calibration dev/calibration/delay_distribution.jl
#
# Pass `--all-families` to calibrate every family in `reference_mle_by_family`
# instead of only each fixture's true DGP family.

using ADTypes: AutoForwardDiff
using Distributions:
    Gamma, LogNormal, Normal, UnivariateDistribution, Weibull, ccdf, cdf, mean,
    quantile, std
using FastGaussQuadrature: gausslegendre
using FlexiChains: Extra
using ForwardDiff: ForwardDiff, Dual, partials, value
using JSON: JSON
using Printf: @printf
using Random: Xoshiro
using SpecialFunctions: gamma_inc, loggamma
using Statistics: median, var
using Wren: Wren, @observe, @vn, @wren, nuts
using Wren.Dists: Normal as WNormal

const _GL_NODES, _GL_WEIGHTS = gausslegendre(16)

const _FIXTURE_IDS = (
    "C1_dic_daily_short",
    "C2_dic_mixed_windows",
    "C3_rcens_dic",
    "C4_outbreak_trunc_partial",
    "F1e_dic_tilted_primary",
    "F5_serial_interval_signed",
)

const _SUMMARIES = ("mean", "sd", "q50", "q95")

struct DelayCellIndex
    lo_idx::Int
    hi_idx::Int
    denom_idx::Int
    rc_idx::Int
    cnt::Int
end

struct DelayDataset
    cdf_points::Vector{Tuple{Float64, Float64}}
    rc_points::Vector{Tuple{Float64, Float64}}
    cells::Vector{DelayCellIndex}
end

# ---------------------------------------------------------------------------
# ForwardDiff-compatible distribution CDF / CCDF helpers
# ---------------------------------------------------------------------------

function _gamma_cdf_ccdf(a::Real, θ::Real, x::Float64)
    T = promote_type(typeof(a), typeof(θ), Float64)
    if x <= 0.0
        return (zero(T), one(T))
    end
    a_v = Float64(value(a))
    θ_v = Float64(value(θ))
    z = x / θ_v
    p, q = gamma_inc(a_v, z, 0)
    if a isa Dual || θ isa Dual
        # Exact dP/dz = z^(a-1) exp(-z) / Gamma(a) and finite-difference dP/da.
        dp_dz = exp((a_v - 1.0) * log(z) - z - loggamma(a_v))
        dp_dθ = dp_dz * (-x / (θ_v * θ_v))
        h = 1.0e-7 * max(1.0, a_v)
        p_hi, _ = gamma_inc(a_v + h, z, 0)
        dp_da = (p_hi - p) / h
        Tag = a isa Dual ? ForwardDiff.tagtype(typeof(a)) : ForwardDiff.tagtype(typeof(θ))
        pa = a isa Dual ? partials(a) : zero(partials(θ))
        pθ = θ isa Dual ? partials(θ) : zero(partials(a))
        dp = dp_da * pa + dp_dθ * pθ
        return (Dual{Tag}(p, dp), Dual{Tag}(q, -dp))
    end
    return (p, q)
end

_latent_cdf(d::Gamma, x::Float64) = _gamma_cdf_ccdf(d.α, d.θ, x)[1]
_latent_ccdf(d::Gamma, x::Float64) = _gamma_cdf_ccdf(d.α, d.θ, x)[2]
_latent_cdf(d::UnivariateDistribution, x::Float64) = cdf(d, x)
_latent_ccdf(d::UnivariateDistribution, x::Float64) = ccdf(d, x)

function _primary_density(u::Float64, wp::Float64, r_tilt::Float64)::Float64
    if abs(r_tilt) < 1.0e-12
        return 1.0 / wp
    end
    return r_tilt * exp(r_tilt * u) / expm1(r_tilt * wp)
end

"""
Primary-censored CDF `F_S(x)` via 32-node Gauss-Legendre quadrature over the
smooth active sub-interval `[0, min(x, wp)]` (for positive-support delays) or
`[0, wp]` (for signed-support delays).
"""
function _pc_cdf(
        dist::UnivariateDistribution,
        x::Float64,
        wp::Float64,
        r_tilt::Float64,
        signed_support::Bool,
    )
    T = promote_type(typeof(mean(dist)), Float64)
    if !signed_support && x <= 0.0
        return zero(T)
    end
    upper = signed_support ? wp : min(x, wp)
    half = 0.5 * upper
    acc = zero(T)
    @inbounds for j in eachindex(_GL_NODES)
        u = half * (_GL_NODES[j] + 1.0)
        w = half * _GL_WEIGHTS[j] * _primary_density(u, wp, r_tilt)
        acc += w * _latent_cdf(dist, x - u)
    end
    return acc
end

"""
Primary-censored survival probability `1 - F_S(x)` computed directly from
`ccdf` to avoid cancellation in the upper tail.
"""
function _pc_ccdf(
        dist::UnivariateDistribution,
        x::Float64,
        wp::Float64,
        r_tilt::Float64,
        signed_support::Bool,
    )
    T = promote_type(typeof(mean(dist)), Float64)
    if !signed_support && x <= 0.0
        return one(T)
    end
    half = 0.5 * wp
    acc = zero(T)
    @inbounds for j in eachindex(_GL_NODES)
        u = half * (_GL_NODES[j] + 1.0)
        w = half * _GL_WEIGHTS[j] * _primary_density(u, wp, r_tilt)
        t = x - u
        surv = (!signed_support && t <= 0.0) ? one(T) : _latent_ccdf(dist, t)
        acc += w * surv
    end
    return acc
end

function _dataset_loglik(
        dist::UnivariateDistribution,
        data::DelayDataset,
        r_tilt::Float64,
        is_truncated::Bool,
        signed_support::Bool,
    )
    T = promote_type(typeof(mean(dist)), Float64)
    cdf_vals = Vector{T}(undef, length(data.cdf_points))
    @inbounds for i in eachindex(data.cdf_points)
        wp, x = data.cdf_points[i]
        cdf_vals[i] = _pc_cdf(dist, x, wp, r_tilt, signed_support)
    end
    rc_vals = Vector{T}(undef, length(data.rc_points))
    @inbounds for i in eachindex(data.rc_points)
        wp, x = data.rc_points[i]
        rc_vals[i] = _pc_ccdf(dist, x, wp, r_tilt, signed_support)
    end

    ll = zero(T)
    @inbounds for c in data.cells
        if c.rc_idx > 0
            sv = rc_vals[c.rc_idx]
            value(sv) > 1.0e-300 || return T(-Inf)
            ll += c.cnt * log(sv)
        elseif is_truncated
            denom = cdf_vals[c.denom_idx]
            num = cdf_vals[c.hi_idx] - cdf_vals[c.lo_idx]
            (value(denom) > 1.0e-300 && value(num) > 1.0e-300) || return T(-Inf)
            ll += c.cnt * log(num / denom)
        else
            num = cdf_vals[c.hi_idx] - cdf_vals[c.lo_idx]
            value(num) > 1.0e-300 || return T(-Inf)
            ll += c.cnt * log(num)
        end
    end
    return ll
end

# ---------------------------------------------------------------------------
# CSV loading and pre-indexed unique-interval aggregation
# ---------------------------------------------------------------------------

function _load_delay_dataset(
        csv_path::AbstractString;
        is_truncated::Bool,
        signed_support::Bool,
    )::DelayDataset
    counts = Dict{Tuple{Float64, Float64, Float64, Float64, Bool}, Int}()
    open(csv_path, "r") do io
        header = readline(io)
        header == "id,p_lower,p_upper,s_lower,s_upper,is_right_censored,obs_cutoff" ||
            error("Unexpected CSV header in $csv_path: $header")
        for line in eachline(io)
            isempty(strip(line)) && continue
            parts = split(line, ',')
            p_l = parse(Float64, parts[2])
            p_u = parse(Float64, parts[3])
            is_rc = parse(Int, parts[6]) == 1
            cutoff = isempty(parts[7]) ? NaN : parse(Float64, parts[7])
            wp = round(p_u - p_l; digits = 8)
            if is_rc
                d_val = round(cutoff - p_l; digits = 8)
                key = (wp, 0.0, 0.0, d_val, true)
            else
                s_l = parse(Float64, parts[4])
                s_u = parse(Float64, parts[5])
                lo = signed_support ? round(s_l - p_l; digits = 8) :
                    round(max(0.0, s_l - p_l); digits = 8)
                raw_hi = signed_support ? round(s_u - p_l; digits = 8) :
                    round(max(0.0, s_u - p_l); digits = 8)
                d_val = isnan(cutoff) ? NaN : round(cutoff - p_l; digits = 8)
                key = (wp, lo, raw_hi, d_val, false)
            end
            counts[key] = get(counts, key, 0) + 1
        end
    end

    cdf_map = Dict{Tuple{Float64, Float64}, Int}()
    cdf_points = Tuple{Float64, Float64}[]
    rc_map = Dict{Tuple{Float64, Float64}, Int}()
    rc_points = Tuple{Float64, Float64}[]
    get_cdf_idx(wp, x) = get!(cdf_map, (wp, x)) do
        push!(cdf_points, (wp, x))
        return length(cdf_points)
    end
    get_rc_idx(wp, x) = get!(rc_map, (wp, x)) do
        push!(rc_points, (wp, x))
        return length(rc_points)
    end

    cells = DelayCellIndex[]
    sizehint!(cells, length(counts))
    for ((wp, lo, raw_hi, d_val, is_rc), cnt) in counts
        if is_rc
            push!(cells, DelayCellIndex(0, 0, 0, get_rc_idx(wp, d_val), cnt))
        elseif is_truncated
            hi = min(raw_hi, d_val)
            push!(
                cells,
                DelayCellIndex(
                    get_cdf_idx(wp, lo),
                    get_cdf_idx(wp, hi),
                    get_cdf_idx(wp, d_val),
                    0,
                    cnt,
                ),
            )
        else
            push!(
                cells,
                DelayCellIndex(get_cdf_idx(wp, lo), get_cdf_idx(wp, raw_hi), 0, 0, cnt),
            )
        end
    end
    return DelayDataset(cdf_points, rc_points, cells)
end

# ---------------------------------------------------------------------------
# Wren.jl custom observation distribution and @wren models
# ---------------------------------------------------------------------------

struct DelayCellsDist{D <: UnivariateDistribution}
    dist::D
    r_tilt::Float64
    is_truncated::Bool
    signed_support::Bool
end

function Wren.logdensityof(d::DelayCellsDist, data::DelayDataset)
    return _dataset_loglik(d.dist, data, d.r_tilt, d.is_truncated, d.signed_support)
end

# Generic weakly informative priors (never tuned to canonical fixtures):
# - Positive-support families share a natural-scale log-location Normal(1.0, 1.5)
#   and log-dispersion Normal(-0.5, 0.75) / Normal(0.5, 0.75).
# - Signed Normal family uses Normal(0.0, 5.0) for mean and Normal(0.5, 1.0) for log-sd.

@wren function delay_lognormal(cells, r_tilt, is_truncated, loc_prior_mean)
    meanlog ~ WNormal(loc_prior_mean, 1.5)
    log_sdlog ~ WNormal(-0.5, 0.75)
    @observe cells ~ DelayCellsDist(
        LogNormal(meanlog, exp(log_sdlog)), r_tilt, is_truncated, false
    )
end

@wren function delay_gamma(cells, r_tilt, is_truncated, loc_prior_mean)
    log_mean ~ WNormal(loc_prior_mean, 1.5)
    log_cv ~ WNormal(-0.5, 0.75)
    cv = exp(log_cv)
    shape = inv(cv * cv)
    scale = exp(log_mean) * cv * cv
    @observe cells ~ DelayCellsDist(Gamma(shape, scale), r_tilt, is_truncated, false)
end

@wren function delay_weibull(cells, r_tilt, is_truncated, loc_prior_mean)
    log_scale ~ WNormal(loc_prior_mean, 1.5)
    log_shape ~ WNormal(0.5, 0.75)
    @observe cells ~ DelayCellsDist(
        Weibull(exp(log_shape), exp(log_scale)), r_tilt, is_truncated, false
    )
end

@wren function delay_normal(cells, r_tilt, is_truncated, loc_prior_mean)
    mu ~ WNormal(loc_prior_mean, 5.0)
    log_sd ~ WNormal(0.5, 1.0)
    @observe cells ~ DelayCellsDist(Normal(mu, exp(log_sd)), r_tilt, is_truncated, true)
end

function _split_rhat(draws::AbstractMatrix{<:Real})::Float64
    n_iter, n_chains = size(draws)
    half = div(n_iter, 2)
    chains = Matrix{Float64}(undef, half, 2 * n_chains)
    for c in 1:n_chains
        chains[:, 2 * c - 1] = Float64.(draws[1:half, c])
        chains[:, 2 * c] = Float64.(draws[(half + 1):(2 * half), c])
    end
    m = size(chains, 2)
    chain_means = [sum(@view(chains[:, j])) / half for j in 1:m]
    chain_vars = [var(@view(chains[:, j])) for j in 1:m]
    w = sum(chain_vars) / m
    b = half * var(chain_means)
    var_hat = ((half - 1) / half) * w + b / half
    return w > 0.0 ? sqrt(var_hat / w) : 1.0
end

function _sample_family(
        family::AbstractString,
        data::DelayDataset;
        r_tilt::Float64,
        is_truncated::Bool,
        seed::Int,
        niters::Int = 1000,
        nchains::Int = 4,
        loc_prior_mean::Union{Nothing, Float64} = nothing,
    )
    rng = Xoshiro(seed)
    if family == "LogNormal"
        p_loc = something(loc_prior_mean, 1.0)
        model = delay_lognormal(data, r_tilt, is_truncated, p_loc)
        ch = nuts(
            rng,
            model,
            niters,
            nchains;
            adtype = AutoForwardDiff(),
            init = Wren.VarNamedTuple((; meanlog = p_loc, log_sdlog = -0.5)),
            progress = false,
        )
        p1 = Array(ch[@vn(meanlog)])
        p2 = Array(ch[@vn(log_sdlog)])
        dists = [LogNormal(p1[i], exp(p2[i])) for i in eachindex(p1)]
    elseif family == "Gamma"
        p_loc = something(loc_prior_mean, 1.0)
        model = delay_gamma(data, r_tilt, is_truncated, p_loc)
        ch = nuts(
            rng,
            model,
            niters,
            nchains;
            adtype = AutoForwardDiff(),
            init = Wren.VarNamedTuple((; log_mean = p_loc, log_cv = -0.5)),
            progress = false,
        )
        p1 = Array(ch[@vn(log_mean)])
        p2 = Array(ch[@vn(log_cv)])
        dists = [
            begin
                cv = exp(p2[i])
                Gamma(inv(cv * cv), exp(p1[i]) * cv * cv)
            end for i in eachindex(p1)
        ]
    elseif family == "Weibull"
        p_loc = something(loc_prior_mean, 1.0)
        model = delay_weibull(data, r_tilt, is_truncated, p_loc)
        ch = nuts(
            rng,
            model,
            niters,
            nchains;
            adtype = AutoForwardDiff(),
            init = Wren.VarNamedTuple((; log_scale = p_loc, log_shape = 0.5)),
            progress = false,
        )
        p1 = Array(ch[@vn(log_scale)])
        p2 = Array(ch[@vn(log_shape)])
        dists = [Weibull(exp(p2[i]), exp(p1[i])) for i in eachindex(p1)]
    elseif family == "Normal"
        p_loc = something(loc_prior_mean, 0.0)
        model = delay_normal(data, r_tilt, is_truncated, p_loc)
        ch = nuts(
            rng,
            model,
            niters,
            nchains;
            adtype = AutoForwardDiff(),
            init = Wren.VarNamedTuple((; mu = p_loc, log_sd = 0.5)),
            progress = false,
        )
        p1 = Array(ch[@vn(mu)])
        p2 = Array(ch[@vn(log_sd)])
        dists = [Normal(p1[i], exp(p2[i])) for i in eachindex(p1)]
    else
        error("Unsupported delay family: $family")
    end

    summaries = Dict{String, Vector{Float64}}(
        "mean" => Float64[mean(d) for d in dists],
        "sd" => Float64[std(d) for d in dists],
        "q50" => Float64[quantile(d, 0.5) for d in dists],
        "q95" => Float64[quantile(d, 0.95) for d in dists],
    )
    max_rhat = max(_split_rhat(p1), _split_rhat(p2))
    n_div = sum(ch[Extra(:is_divergent)])
    return (; summaries, max_rhat, n_div, p1_draws = vec(Float64.(p1)))
end

function _dist_from_tier1_point(pt::AbstractDict)::UnivariateDistribution
    fam = String(pt["family"])
    p = pt["params"]
    if fam == "LogNormal"
        return LogNormal(Float64(p["meanlog"]), Float64(p["sdlog"]))
    elseif fam == "Gamma"
        return Gamma(Float64(p["shape"]), Float64(p["scale"]))
    elseif fam == "Weibull"
        return Weibull(Float64(p["shape"]), Float64(p["scale"]))
    elseif fam == "Normal"
        return Normal(Float64(p["mean"]), Float64(p["sd"]))
    end
    error("Unsupported Tier 1 family: $fam")
end

function _verify_tier1_likelihood(
        t1::AbstractDict,
        data::DelayDataset,
        r_tilt::Float64,
        is_truncated::Bool,
        signed_support::Bool,
    )::Float64
    pts = t1["eval_points"]
    ll_a = _dataset_loglik(
        _dist_from_tier1_point(pts["theta_a"]), data, r_tilt, is_truncated, signed_support
    )
    ll_b = _dataset_loglik(
        _dist_from_tier1_point(pts["theta_b"]), data, r_tilt, is_truncated, signed_support
    )
    ll_c = _dataset_loglik(
        _dist_from_tier1_point(pts["theta_c"]), data, r_tilt, is_truncated, signed_support
    )
    ref_ab = Float64(t1["dataset_loglik"]["delta_ll_a_minus_b"])
    ref_ac = Float64(t1["dataset_loglik"]["delta_ll_a_minus_c"])
    err_ab = abs((ll_a - ll_b) - ref_ab)
    err_ac = abs((ll_a - ll_c) - ref_ac)
    return max(err_ab, err_ac)
end

function _grade_posterior(
        summaries::Dict{String, Vector{Float64}},
        ref_mle::AbstractDict,
        primary_check::AbstractDict,
        truth_summary::AbstractDict,
        truth_bands::AbstractDict;
        check_truth::Bool,
    )
    max_se_lim = Float64(primary_check["bayesian_median_max_se"])
    max_ep_lim = Float64(primary_check["ci95_endpoint_max_frac_of_ref_width"])
    max_wr_lim = Float64(primary_check["ci95_max_width_ratio"])
    ep_summaries = Set(String.(primary_check["ci95_endpoint_summaries"]))

    rows = NamedTuple[]
    all_pass = true
    for k in _SUMMARIES
        draws = summaries[k]
        med = median(draws)
        lo, hi = quantile(draws, (0.025, 0.975))
        ref_v = Float64(ref_mle[k])
        ref_se = Float64(ref_mle["se"][k])
        ref_ci = Float64.(ref_mle["ci95"][k])
        ref_w = Float64(ref_mle["ci95_width"][k])

        se_offset = abs(med - ref_v) / ref_se
        ep_offset = max(abs(lo - ref_ci[1]), abs(hi - ref_ci[2])) / ref_w
        width_ratio = (hi - lo) / ref_w
        rel_truth = abs(med - Float64(truth_summary[k])) / abs(Float64(truth_summary[k]))
        truth_ok = !check_truth || (rel_truth <= Float64(truth_bands[k]))

        ep_ok = !(k in ep_summaries) || (ep_offset <= max_ep_lim)
        pass = (se_offset <= max_se_lim) && ep_ok && (width_ratio <= max_wr_lim) && truth_ok
        all_pass &= pass
        push!(
            rows,
            (;
                summary = k,
                se_offset,
                ep_offset,
                width_ratio,
                rel_truth,
                ep_binding = k in ep_summaries,
                pass,
            ),
        )
    end
    return (; all_pass, rows)
end

function run_calibration(;
        all_families::Bool = false,
        niters::Int = 1000,
        nchains::Int = 4,
        base_seed::Int = 202604,
    )
    repo_root = normpath(joinpath(@__DIR__, "..", ".."))
    fixtures_dir = joinpath(repo_root, "skills", "delay-distribution", "assets", "fixtures")
    manifest = JSON.parse(read(joinpath(fixtures_dir, "data", "manifest.json"), String))
    by_id = Dict(String(f["id"]) => f for f in manifest["fixtures"])

    println("Calibrating delay-distribution Tier 2 tolerances via Wren.jl NUTS")
    println("  Sampler: Wren.nuts (AutoForwardDiff), $nchains chains x $niters draws")
    println("  Mode: ", all_families ? "all reference families" : "true DGP family per fixture")
    println()

    overall_pass = true
    c1_baseline_p1 = nothing

    for (idx, id) in enumerate(_FIXTURE_IDS)
        entry = by_id[id]
        signed_support = String(entry["support"]) == "signed_real"
        is_truncated = String(entry["ascertainment"]) == "secondary"
        # Mirror Stage 03 convention: apply exponential tilt on wide tilted primary windows
        # (F1e, w_P = 7) and Uniform(0, 1) on daily windows (C4 daily primary differs <0.06 SE).
        r_tilt = id == "F1e_dic_tilted_primary" ? Float64(entry["growth_rate_r"]) : 0.0

        csv_path = joinpath(fixtures_dir, String(entry["file"]))
        data = _load_delay_dataset(
            csv_path; is_truncated = is_truncated, signed_support = signed_support
        )
        t1 = JSON.parse(
            read(joinpath(fixtures_dir, String(entry["tier1_reference"])), String)
        )
        t2 = JSON.parse(
            read(joinpath(fixtures_dir, String(entry["tier2_reference"])), String)
        )

        t1_err = _verify_tier1_likelihood(t1, data, r_tilt, is_truncated, signed_support)
        t1_ok = t1_err <= 1.0e-5
        overall_pass &= t1_ok

        true_fam = String(t2["true_dgp"]["family"])
        fams = all_families ? sort!(collect(keys(t2["reference_mle_by_family"]))) : [true_fam]

        @printf(
            "=== %s (cells=%d, cdf_pts=%d, Tier 1 max |Δll err|=%.2e [%s]) ===\n",
            id,
            length(data.cells),
            length(data.cdf_points),
            t1_err,
            t1_ok ? "OK" : "FAIL",
        )
        for (fidx, fam) in enumerate(fams)
            res = _sample_family(
                fam,
                data;
                r_tilt = r_tilt,
                is_truncated = is_truncated,
                seed = base_seed + 100 * idx + fidx,
                niters = niters,
                nchains = nchains,
            )
            if id == "C1_dic_daily_short" && fam == true_fam
                c1_baseline_p1 = res.p1_draws
            end

            grade = _grade_posterior(
                res.summaries,
                t2["reference_mle_by_family"][fam],
                t2["primary_check"],
                t2["true_dgp"]["summary"],
                t2["secondary_truth_bands_rel"];
                check_truth = (fam == true_fam),
            )
            conv_ok = res.max_rhat <= 1.02 && res.n_div == 0
            fit_ok = grade.all_pass && conv_ok
            overall_pass &= fit_ok

            @printf(
                "  Family: %-9s | max_Rhat=%.4f | div=%d | status=%s\n",
                fam,
                res.max_rhat,
                res.n_div,
                fit_ok ? "PASS" : "FAIL",
            )
            println("    summary | |med-mle|/SE | CrI_ep/ref_w | CrI_w/ref_w | rel_truth | pass")
            for r in grade.rows
                ep_tag = r.ep_binding ? "*" : " "
                @printf(
                    "    %-7s | %12.4f | %11.4f%s | %11.4f | %9.4f | %s\n",
                    r.summary,
                    r.se_offset,
                    r.ep_offset,
                    ep_tag,
                    r.width_ratio,
                    r.rel_truth,
                    r.pass ? "PASS" : "FAIL",
                )
            end
        end
        println()
    end

    # Stage 03 Step 3 data-dominance check on C1 (shifted location prior +0.5).
    c1_entry = by_id["C1_dic_daily_short"]
    c1_data = _load_delay_dataset(
        joinpath(fixtures_dir, String(c1_entry["file"]));
        is_truncated = false,
        signed_support = false,
    )
    c1_shifted = _sample_family(
        "LogNormal",
        c1_data;
        r_tilt = 0.0,
        is_truncated = false,
        seed = base_seed + 999,
        niters = niters,
        nchains = nchains,
        loc_prior_mean = 1.5,
    )
    base_sd = std(c1_baseline_p1)
    shift_in_sd = abs(median(c1_shifted.p1_draws) - median(c1_baseline_p1)) / base_sd
    sd_ratio = base_sd / 1.5
    dom_ok = shift_in_sd < 0.25 && sd_ratio < 0.2
    overall_pass &= dom_ok
    println("=== C1 Data-Dominance Check (+0.5 location prior shift) ===")
    @printf(
        "  |Δmedian|/post_sd = %.4f (< 0.25), post_sd/prior_sd = %.4f (< 0.20) => %s\n\n",
        shift_in_sd,
        sd_ratio,
        dom_ok ? "PASS" : "FAIL",
    )

    println("Overall Bayesian NUTS calibration result: ", overall_pass ? "ALL PASS" : "FAILED")
    overall_pass || error("One or more delay-distribution Bayesian NUTS calibration checks failed")
    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__
    all_fams = "--all-families" in ARGS
    run_calibration(; all_families = all_fams)
end
