# Deterministic generator and verifier for `skills/transmission-pairs/assets/fixtures/`.
# Produces three canonical static fixtures (P1 signed daily-DIC pairs, P2 ambiguous
# multi-infector clusters, P3 joint incubation + serial-interval GI deconvolution)
# with Tier 1 off-truth checks, Tier 2 reference estimators and negative controls,
# 1-indexed GI PMF handoff, and SHA256SUMS.

"""
    TransmissionPairsFixtures

Internal generator and verification helpers for the `transmission-pairs` skill
static CSV and JSON fixture suite under `skills/transmission-pairs/assets/fixtures/`.
"""
module TransmissionPairsFixtures

using CensoredDistributions: AnalyticalSolver, primary_censored
using Distributions: Gamma, Normal, Uniform, cdf, pdf
using Integrals: IntegralProblem, QuadGKJL, solve
using Optim: Optim, NelderMead, optimize
using Printf: @printf
using Random: MersenneTwister
using Statistics: mean, std

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION

const FIXTURE_IDS = (
    "P1_signed_dic_pairs",
    "P2_ambiguous_multi_infector",
    "P3_joint_gi_from_si_and_ip",
)

# ---------------------------------------------------------------------------
# Deterministic sorted-key JSON writer (JSON v1.0 / v1.13 invariant)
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
        elseif all(
                x -> x isa Number || x isa AbstractString || x isa Bool || x === nothing,
                val,
            ) && length(val) <= 8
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
# Exact daily-DIC kernels and quadrature verification
# ---------------------------------------------------------------------------

function _normal_antideriv(x::Float64, mu::Float64, sigma::Float64)::Float64
    d = Normal(mu, sigma)
    return (x - mu) * cdf(d, x) + (sigma^2) * pdf(d, x)
end

"""
Exact probability `P(floor(t1 + S) == k)` for `t1 ~ Uniform(0, 1)` and
`S ~ Normal(mu, sigma)`.
"""
function _signed_normal_dic_prob(k::Int, mu::Float64, sigma::Float64)::Float64
    sigma > 0.0 || return 0.0
    p = _normal_antideriv(Float64(k + 1), mu, sigma) -
        2.0 * _normal_antideriv(Float64(k), mu, sigma) +
        _normal_antideriv(Float64(k - 1), mu, sigma)
    return max(p, 1.0e-300)
end

function verify_signed_dic_vs_quadgk()::Float64
    mu = 3.2
    sigma = 3.0
    d = Normal(mu, sigma)
    max_err = 0.0
    for k in (-4, -1, 0, 2, 5, 10)
        exact = _signed_normal_dic_prob(k, mu, sigma)
        prob = IntegralProblem(
            (u, _) -> cdf(d, Float64(k + 1) - u) - cdf(d, Float64(k) - u),
            (0.0, 1.0),
        )
        num = Float64(solve(prob, QuadGKJL(); reltol = 1.0e-12, abstol = 1.0e-13).u)
        max_err = max(max_err, abs(exact - num))
    end
    return max_err
end

function _gamma_dic_prob(k::Int, alpha::Float64, theta::Float64)::Float64
    (alpha > 0.0 && theta > 0.0 && k >= 0) || return 0.0
    pc = primary_censored(Gamma(alpha, theta), Uniform(0.0, 1.0); method = AnalyticalSolver())
    p = cdf(pc, Float64(k + 1)) - cdf(pc, Float64(k))
    return max(p, 0.0)
end

function _si_deconv_cf_integrand(
        w::Float64,
        k::Float64,
        alpha_g::Float64,
        theta_g::Float64,
        alpha_i::Float64,
        theta_i::Float64,
    )::Float64
    if w == 0.0
        return 1.0
    end
    # Characteristic function of GI ~ Gamma(alpha_g, theta_g): (1 - i*theta_g*w)^(-alpha_g)
    r_g = 1.0 + (theta_g * w)^2
    amp_g = r_g^(-0.5 * alpha_g)
    phase_g = alpha_g * atan(theta_g * w)
    # Characteristic function of IP_2 - IP_1: (1 + (theta_i * w)^2)^(-alpha_i)
    amp_i = (1.0 + (theta_i * w)^2)^(-alpha_i)
    # Daily DIC triangular kernel: (sin(w/2)/(w/2))^2
    half_w = 0.5 * w
    sinc_sq = (sin(half_w) / half_w)^2
    return amp_g * amp_i * sinc_sq * cos(phase_g - w * k)
end

"""
Exact daily-DIC integer probability `P(s_lower - p_lower == k)` for
`SI = GI + IP_2 - IP_1` with `GI ~ Gamma(alpha_g, theta_g)` and independent
`IP_1, IP_2 ~ Gamma(alpha_i, theta_i)`, evaluated via Fourier inversion on a
fixed composite midpoint grid (200 points on `[0, 12]`).
"""
function _si_deconv_dic_prob(
        k::Int,
        alpha_g::Float64,
        theta_g::Float64,
        alpha_i::Float64,
        theta_i::Float64,
    )::Float64
    (alpha_g > 0.0 && theta_g > 0.0 && alpha_i > 0.0 && theta_i > 0.0) || return 1.0e-300
    wmax = 12.0
    npts = 200
    h = wmax / npts
    kf = Float64(k)
    acc = 0.0
    for j in 1:npts
        w = (j - 0.5) * h
        acc += _si_deconv_cf_integrand(w, kf, alpha_g, theta_g, alpha_i, theta_i)
    end
    return max((h / pi) * acc, 1.0e-300)
end

function verify_si_deconv_vs_quadgk()::Float64
    alpha_g = 6.25
    theta_g = 0.8
    alpha_i = 4.0
    theta_i = 1.25
    max_err = 0.0
    for k in (-4, -1, 0, 3, 5, 10, 15)
        fast = _si_deconv_dic_prob(k, alpha_g, theta_g, alpha_i, theta_i)
        kf = Float64(k)
        prob = IntegralProblem(
            (w, _) -> _si_deconv_cf_integrand(
                Float64(w), kf, alpha_g, theta_g, alpha_i, theta_i
            ),
            (0.0, 25.0),
        )
        ref = Float64(solve(prob, QuadGKJL(); reltol = 1.0e-12, abstol = 1.0e-13).u) / pi
        max_err = max(max_err, abs(fast - ref))
    end
    return max_err
end

function _gi_pmf_lag1(alpha_g::Float64, theta_g::Float64, d_gen::Int)::Vector{Float64}
    raw = Float64[_gamma_dic_prob(k, alpha_g, theta_g) for k in 1:d_gen]
    s = sum(raw)
    return raw ./ s
end

function _hessian_cov(nll, xhat::Vector{Float64}; eps::Float64 = 1.0e-4)::Matrix{Float64}
    n = length(xhat)
    H = zeros(Float64, n, n)
    f0 = nll(xhat)
    for i in 1:n
        hi = eps * max(abs(xhat[i]), 1.0)
        xp = copy(xhat)
        xm = copy(xhat)
        xp[i] += hi
        xm[i] -= hi
        H[i, i] = (nll(xp) - 2.0 * f0 + nll(xm)) / (hi^2)
        for j in (i + 1):n
            hj = eps * max(abs(xhat[j]), 1.0)
            xpp = copy(xhat)
            xpm = copy(xhat)
            xmp = copy(xhat)
            xmm = copy(xhat)
            xpp[i] += hi
            xpp[j] += hj
            xpm[i] += hi
            xpm[j] -= hj
            xmp[i] -= hi
            xmp[j] += hj
            xmm[i] -= hi
            xmm[j] -= hj
            val = (nll(xpp) - nll(xpm) - nll(xmp) + nll(xmm)) / (4.0 * hi * hj)
            H[i, j] = val
            H[j, i] = val
        end
    end
    return inv(H)
end

function _count_map(vals::Vector{Int})::Vector{Pair{Int, Int}}
    counts = Dict{Int, Int}()
    for v in vals
        counts[v] = get(counts, v, 0) + 1
    end
    return sort!(collect(counts); by = first)
end

# ---------------------------------------------------------------------------
# Fixture P1: signed daily-DIC transmission pairs
# ---------------------------------------------------------------------------

function _build_p1(data_dir::String; seed_salt::Int = 0)
    rng = MersenneTwister(20260511 + seed_salt)
    true_mu = 3.2
    true_sd = 3.0
    n_pairs = 260
    d_true = Normal(true_mu, true_sd)

    ks = Int[]
    csv_path = joinpath(data_dir, "P1_signed_dic_pairs.csv")
    open(csv_path, "w") do io
        write(
            io,
            "pair_id,p_lower,p_upper,s_lower,s_upper,direction_confidence,obs_cutoff\n",
        )
        for i in 1:n_pairs
            t1 = rand(rng)
            si = rand(rng, d_true)
            t2 = t1 + si
            s_l = floor(Int, t2)
            push!(ks, s_l)
            @printf(io, "%d,0.0,1.0,%.1f,%.1f,high,100.0\n", i, Float64(s_l), Float64(s_l + 1))
        end
    end

    agg = _count_map(ks)
    ll_p1(mu, sigma) = sum(cnt * log(_signed_normal_dic_prob(k, mu, sigma)) for (k, cnt) in agg)

    nll(x) = -ll_p1(x[1], exp(x[2]))
    res = optimize(
        nll,
        [mean(ks), log(std(ks))],
        NelderMead(),
        Optim.Options(; x_abstol = 1.0e-10, f_abstol = 1.0e-12, iterations = 4000),
    )
    xhat = Optim.minimizer(res)
    mu_hat = xhat[1]
    sd_hat = exp(xhat[2])
    cov_p1 = _hessian_cov(nll, xhat)
    se_mu = sqrt(max(cov_p1[1, 1], 0.0))
    se_sd = sd_hat * sqrt(max(cov_p1[2, 2], 0.0))
    presymp_hat = cdf(Normal(mu_hat, sd_hat), 0.0)
    presymp_true = cdf(d_true, 0.0)

    # Off-truth Tier 1 checks
    pt_a = (mu = 2.5, sd = 2.4)
    pt_b = (mu = 4.5, sd = 3.8)
    ll_a = ll_p1(pt_a.mu, pt_a.sd)
    ll_b = ll_p1(pt_b.mu, pt_b.sd)
    delta_ll = abs(ll_a - ll_b)

    # Negative controls
    pos_ks = filter(>=(0), ks)
    agg_pos = _count_map(pos_ks)
    nll_pos(x) = -sum(
        cnt * log(_signed_normal_dic_prob(k, x[1], exp(x[2]))) for (k, cnt) in agg_pos
    )
    x_pos = Optim.minimizer(
        optimize(
            nll_pos,
            [mean(pos_ks), log(std(pos_ks))],
            NelderMead(),
            Optim.Options(; x_abstol = 1.0e-10, f_abstol = 1.0e-12, iterations = 4000),
        ),
    )

    rev_ks = Int[abs(k) for k in ks]
    agg_rev = _count_map(rev_ks)
    nll_rev(x) = -sum(
        cnt * log(_signed_normal_dic_prob(k, x[1], exp(x[2]))) for (k, cnt) in agg_rev
    )
    x_rev = Optim.minimizer(
        optimize(
            nll_rev,
            [mean(rev_ks), log(std(rev_ks))],
            NelderMead(),
            Optim.Options(; x_abstol = 1.0e-10, f_abstol = 1.0e-12, iterations = 4000),
        ),
    )

    # Midpoint naive ignores DIC and treats integer lag k as exact Normal draw
    mid_mu = mean(ks)
    mid_sd = sqrt(mean((k - mid_mu)^2 for k in ks))
    mid_ll_a = sum(
        cnt * log(max(pdf(Normal(pt_a.mu, pt_a.sd), Float64(k)), 1.0e-300)) for
            (k, cnt) in agg
    )

    band_mu = (mu_hat - 2.5 * se_mu, mu_hat + 2.5 * se_mu)
    band_sd = (sd_hat - 2.5 * se_sd, sd_hat + 2.5 * se_sd)

    tier1 = Dict{String, Any}(
        "off_truth_a" => Dict("mean" => pt_a.mu, "sd" => pt_a.sd, "ll" => ll_a),
        "off_truth_b" => Dict("mean" => pt_b.mu, "sd" => pt_b.sd, "ll" => ll_b),
        "delta_ll" => delta_ll,
        "abs_tol" => 1.0e-6,
    )

    tier2 = Dict{String, Any}(
        "fixture_id" => "P1_signed_dic_pairs",
        "n_pairs" => n_pairs,
        "n_negative_observed" => count(<(0), ks),
        "true_params" => Dict(
            "family" => "Normal",
            "mean" => true_mu,
            "sd" => true_sd,
            "presymptomatic_fraction" => presymp_true,
        ),
        "reference_estimators" => Dict(
            "mle" => Dict(
                "mean" => mu_hat,
                "se_mean" => se_mu,
                "sd" => sd_hat,
                "se_sd" => se_sd,
                "presymptomatic_fraction" => presymp_hat,
                "ll_at_mle" => -Optim.minimum(res),
            ),
        ),
        "tier2_bands" => Dict(
            "mean" => [band_mu[1], band_mu[2]],
            "sd" => [band_sd[1], band_sd[2]],
            "presymptomatic_fraction" => [
                max(0.0, presymp_hat - 0.05),
                min(1.0, presymp_hat + 0.05),
            ],
        ),
        "negative_controls" => Dict(
            "drop_negative_pairs" => Dict(
                "mean" => x_pos[1],
                "sd" => exp(x_pos[2]),
                "presymptomatic_fraction" => 0.0,
                "fails_tier2" => !(band_mu[1] <= x_pos[1] <= band_mu[2]),
            ),
            "reverse_negative_pairs" => Dict(
                "mean" => x_rev[1],
                "sd" => exp(x_rev[2]),
                "presymptomatic_fraction" => 0.0,
                "fails_tier2" => !(band_mu[1] <= x_rev[1] <= band_mu[2]),
            ),
            "midpoint_naive" => Dict(
                "mean" => mid_mu,
                "sd" => mid_sd,
                "ll_at_off_truth_a" => mid_ll_a,
                "tier1_ll_error" => abs(mid_ll_a - ll_a),
                "fails_tier2" => abs(mid_ll_a - ll_a) > 1.0,
            ),
        ),
    )

    manifest_entry = Dict{String, Any}(
        "csv" => "P1_signed_dic_pairs.csv",
        "n_rows" => n_pairs,
        "regime" => "signed_daily_dic_known_direction",
        "trigger" => "mandatory",
    )
    return tier1, tier2, manifest_entry
end

# ---------------------------------------------------------------------------
# Fixture P2: ambiguous multi-infector clusters
# ---------------------------------------------------------------------------

const _ClusterInfectee = NamedTuple{
    (:delays, :weights, :is_high_conf),
    Tuple{Vector{Int}, Vector{Float64}, Bool},
}

function _build_p2(data_dir::String; seed_salt::Int = 0)
    rng = MersenneTwister(20260512 + seed_salt)
    true_shape = 4.0
    true_scale = 1.25
    d_true = Gamma(true_shape, true_scale)
    n_high = 90
    n_ambig = 130
    n_total = n_high + n_ambig

    infectees = _ClusterInfectee[]
    csv_path = joinpath(data_dir, "P2_ambiguous_multi_infector.csv")
    row_count = 0
    open(csv_path, "w") do io
        write(
            io,
            "infectee_id,cluster_id,candidate_id,p_lower,p_upper,s_lower,s_upper,prior_weight,is_high_confidence\n",
        )
        for i in 1:n_total
            is_hc = i <= n_high
            cand_onsets = if is_hc
                [0]
            elseif isodd(i)
                [0, 2]
            else
                [0, 2, 4]
            end
            k_cand = length(cand_onsets)
            true_idx = rand(rng, 1:k_cand)
            t1 = Float64(cand_onsets[true_idx]) + rand(rng)
            delay_val = rand(rng, d_true)
            s_l = floor(Int, t1 + delay_val)
            w = 1.0 / k_cand
            delays = Int[s_l - p_l for p_l in cand_onsets]
            weights = fill(w, k_cand)
            push!(infectees, (delays = delays, weights = weights, is_high_conf = is_hc))
            cluster_id = is_hc ? i : (n_high + cld(i - n_high, 2))
            for (c_idx, p_l) in enumerate(cand_onsets)
                row_count += 1
                @printf(
                    io,
                    "%d,%d,%d,%.1f,%.1f,%.1f,%.1f,%.6f,%d\n",
                    i,
                    cluster_id,
                    c_idx,
                    Float64(p_l),
                    Float64(p_l + 1),
                    Float64(s_l),
                    Float64(s_l + 1),
                    w,
                    is_hc ? 1 : 0,
                )
            end
        end
    end

    function _ll_mixture(items::Vector{_ClusterInfectee}, alpha::Float64, theta::Float64)::Float64
        max_d = maximum(maximum(it.delays) for it in items)
        pc = primary_censored(Gamma(alpha, theta), Uniform(0.0, 1.0); method = AnalyticalSolver())
        cache = Float64[max(cdf(pc, Float64(d + 1)) - cdf(pc, Float64(d)), 0.0) for d in 0:max_d]
        total = 0.0
        for it in items
            mix = 0.0
            for (d, w) in zip(it.delays, it.weights)
                if d >= 0
                    mix += w * cache[d + 1]
                end
            end
            total += log(max(mix, 1.0e-300))
        end
        return total
    end

    nll_mix(x) = -_ll_mixture(infectees, exp(x[1]), exp(x[2]))
    res_mix = optimize(
        nll_mix,
        [log(3.5), log(1.3)],
        NelderMead(),
        Optim.Options(; x_abstol = 1.0e-10, f_abstol = 1.0e-12, iterations = 4000),
    )
    x_mix = Optim.minimizer(res_mix)
    a_mix = exp(x_mix[1])
    t_mix = exp(x_mix[2])
    mean_mix = a_mix * t_mix
    sd_mix = sqrt(a_mix) * t_mix
    cov_mix = _hessian_cov(nll_mix, x_mix)
    se_mean_mix = mean_mix * sqrt(
        max(cov_mix[1, 1] + 2.0 * cov_mix[1, 2] + cov_mix[2, 2], 0.0)
    )
    se_sd_mix = sd_mix * sqrt(
        max(0.25 * cov_mix[1, 1] + cov_mix[1, 2] + cov_mix[2, 2], 0.0)
    )

    # High-confidence-only sensitivity estimator
    hc_items = filter(it -> it.is_high_conf, infectees)
    nll_hc(x) = -_ll_mixture(hc_items, exp(x[1]), exp(x[2]))
    x_hc = Optim.minimizer(
        optimize(
            nll_hc,
            [log(3.5), log(1.3)],
            NelderMead(),
            Optim.Options(; x_abstol = 1.0e-10, f_abstol = 1.0e-12, iterations = 4000),
        ),
    )
    a_hc = exp(x_hc[1])
    t_hc = exp(x_hc[2])

    # Off-truth Tier 1 checks
    pt_a = (shape = 3.0, scale = 1.5)
    pt_b = (shape = 5.5, scale = 1.1)
    ll_a = _ll_mixture(infectees, pt_a.shape, pt_a.scale)
    ll_b = _ll_mixture(infectees, pt_b.shape, pt_b.scale)

    # Negative controls: naive nearest preceding onset and naive earliest onset
    nearest_items = _ClusterInfectee[]
    earliest_items = _ClusterInfectee[]
    for it in infectees
        nonneg = filter(>=(0), it.delays)
        d_near = isempty(nonneg) ? 0 : minimum(nonneg)
        d_early = maximum(it.delays)
        push!(nearest_items, (delays = [d_near], weights = [1.0], is_high_conf = it.is_high_conf))
        push!(earliest_items, (delays = [d_early], weights = [1.0], is_high_conf = it.is_high_conf))
    end
    x_near = Optim.minimizer(
        optimize(
            x -> -_ll_mixture(nearest_items, exp(x[1]), exp(x[2])),
            [log(3.0), log(1.2)],
            NelderMead(),
            Optim.Options(; x_abstol = 1.0e-10, f_abstol = 1.0e-12, iterations = 4000),
        ),
    )
    mean_near = exp(x_near[1]) * exp(x_near[2])
    sd_near = sqrt(exp(x_near[1])) * exp(x_near[2])

    x_early = Optim.minimizer(
        optimize(
            x -> -_ll_mixture(earliest_items, exp(x[1]), exp(x[2])),
            [log(4.0), log(1.5)],
            NelderMead(),
            Optim.Options(; x_abstol = 1.0e-10, f_abstol = 1.0e-12, iterations = 4000),
        ),
    )
    mean_early = exp(x_early[1]) * exp(x_early[2])
    sd_early = sqrt(exp(x_early[1])) * exp(x_early[2])

    band_mean = (mean_mix - 0.65, mean_mix + 0.65)
    band_sd = (sd_mix - 0.55, sd_mix + 0.55)

    tier1 = Dict{String, Any}(
        "off_truth_a" => Dict("shape" => pt_a.shape, "scale" => pt_a.scale, "ll" => ll_a),
        "off_truth_b" => Dict("shape" => pt_b.shape, "scale" => pt_b.scale, "ll" => ll_b),
        "delta_ll" => abs(ll_a - ll_b),
        "abs_tol" => 1.0e-6,
    )

    tier2 = Dict{String, Any}(
        "fixture_id" => "P2_ambiguous_multi_infector",
        "n_infectees" => n_total,
        "n_high_confidence" => n_high,
        "n_ambiguous" => n_ambig,
        "true_params" => Dict(
            "family" => "Gamma",
            "shape" => true_shape,
            "scale" => true_scale,
            "mean" => true_shape * true_scale,
            "sd" => sqrt(true_shape) * true_scale,
        ),
        "reference_estimators" => Dict(
            "mixture_mle" => Dict(
                "shape" => a_mix,
                "scale" => t_mix,
                "mean" => mean_mix,
                "se_mean" => se_mean_mix,
                "sd" => sd_mix,
                "se_sd" => se_sd_mix,
                "ll_at_mle" => -Optim.minimum(res_mix),
            ),
            "high_confidence_only_mle" => Dict(
                "shape" => a_hc,
                "scale" => t_hc,
                "mean" => a_hc * t_hc,
                "sd" => sqrt(a_hc) * t_hc,
                "n_pairs" => n_high,
            ),
        ),
        "tier2_bands" => Dict(
            "mean" => [band_mean[1], band_mean[2]],
            "sd" => [band_sd[1], band_sd[2]],
        ),
        "negative_controls" => Dict(
            "naive_nearest_onset" => Dict(
                "mean" => mean_near,
                "sd" => sd_near,
                "fails_tier2" => !(band_mean[1] <= mean_near <= band_mean[2]),
            ),
            "naive_earliest_onset" => Dict(
                "mean" => mean_early,
                "sd" => sd_early,
                "fails_tier2" => !(band_mean[1] <= mean_early <= band_mean[2]),
            ),
        ),
    )

    manifest_entry = Dict{String, Any}(
        "csv" => "P2_ambiguous_multi_infector.csv",
        "n_rows" => row_count,
        "n_infectees" => n_total,
        "regime" => "ambiguous_multi_infector_clusters",
        "trigger" => "ambiguous_infectors_or_clusters",
    )
    return tier1, tier2, manifest_entry
end

# ---------------------------------------------------------------------------
# Fixture P3: joint incubation + serial-interval GI deconvolution
# ---------------------------------------------------------------------------

function _build_p3(data_dir::String; seed_salt::Int = 0)
    rng = MersenneTwister(20260513 + seed_salt)
    true_ag = 6.25
    true_tg = 0.8
    true_ai = 4.0
    true_ti = 1.25
    d_gi = Gamma(true_ag, true_tg)
    d_ip = Gamma(true_ai, true_ti)
    n_ip = 220
    n_si = 260

    ip_ks = Int[]
    ip_path = joinpath(data_dir, "P3_incubation_cohort.csv")
    open(ip_path, "w") do io
        write(io, "case_id,p_lower,p_upper,s_lower,s_upper\n")
        for i in 1:n_ip
            t_inf = rand(rng)
            ip = rand(rng, d_ip)
            s_l = floor(Int, t_inf + ip)
            push!(ip_ks, s_l)
            @printf(io, "%d,0.0,1.0,%.1f,%.1f\n", i, Float64(s_l), Float64(s_l + 1))
        end
    end

    si_ks = Int[]
    si_path = joinpath(data_dir, "P3_serial_pairs.csv")
    open(si_path, "w") do io
        write(io, "pair_id,p_lower,p_upper,s_lower,s_upper\n")
        for i in 1:n_si
            t_onset1 = rand(rng)
            gi = rand(rng, d_gi)
            ip1 = rand(rng, d_ip)
            ip2 = rand(rng, d_ip)
            si = gi + ip2 - ip1
            s_l = floor(Int, t_onset1 + si)
            push!(si_ks, s_l)
            @printf(io, "%d,0.0,1.0,%.1f,%.1f\n", i, Float64(s_l), Float64(s_l + 1))
        end
    end

    agg_ip = _count_map(ip_ks)
    agg_si = _count_map(si_ks)

    function _ll_ip(alpha_i::Float64, theta_i::Float64)::Float64
        pc = primary_censored(Gamma(alpha_i, theta_i), Uniform(0.0, 1.0); method = AnalyticalSolver())
        total = 0.0
        for (k, cnt) in agg_ip
            p = max(cdf(pc, Float64(k + 1)) - cdf(pc, Float64(k)), 1.0e-300)
            total += cnt * log(p)
        end
        return total
    end

    function _ll_si(
            alpha_g::Float64,
            theta_g::Float64,
            alpha_i::Float64,
            theta_i::Float64,
        )::Float64
        total = 0.0
        for (k, cnt) in agg_si
            total += cnt * log(_si_deconv_dic_prob(k, alpha_g, theta_g, alpha_i, theta_i))
        end
        return total
    end

    ll_joint(ag, tg, ai, ti) = _ll_ip(ai, ti) + _ll_si(ag, tg, ai, ti)
    nll_joint(x) = -ll_joint(exp(x[1]), exp(x[2]), exp(x[3]), exp(x[4]))

    res_j = optimize(
        nll_joint,
        [log(5.5), log(0.9), log(3.8), log(1.3)],
        NelderMead(),
        Optim.Options(; x_abstol = 1.0e-9, f_abstol = 1.0e-11, iterations = 6000),
    )
    xj = Optim.minimizer(res_j)
    ag_hat, tg_hat, ai_hat, ti_hat = exp(xj[1]), exp(xj[2]), exp(xj[3]), exp(xj[4])
    gi_mean_hat = ag_hat * tg_hat
    gi_sd_hat = sqrt(ag_hat) * tg_hat
    ip_mean_hat = ai_hat * ti_hat
    ip_sd_hat = sqrt(ai_hat) * ti_hat

    # Off-truth Tier 1 checks
    pt_a = (gi_shape = 5.0, gi_scale = 0.9, ip_shape = 3.5, ip_scale = 1.3)
    pt_b = (gi_shape = 8.0, gi_scale = 0.75, ip_shape = 4.5, ip_scale = 1.15)
    ll_a = ll_joint(pt_a.gi_shape, pt_a.gi_scale, pt_a.ip_shape, pt_a.ip_scale)
    ll_b = ll_joint(pt_b.gi_shape, pt_b.gi_scale, pt_b.ip_shape, pt_b.ip_scale)

    # Negative control: naive SI substitution (fits Normal DIC to SI directly as GI)
    nll_si_naive(x) = -sum(
        cnt * log(_signed_normal_dic_prob(k, x[1], exp(x[2]))) for (k, cnt) in agg_si
    )
    x_naive = Optim.minimizer(
        optimize(
            nll_si_naive,
            [mean(si_ks), log(std(si_ks))],
            NelderMead(),
            Optim.Options(; x_abstol = 1.0e-10, f_abstol = 1.0e-12, iterations = 4000),
        ),
    )
    naive_mean = x_naive[1]
    naive_sd = exp(x_naive[2])

    d_gen = 20
    gi_pmf = _gi_pmf_lag1(ag_hat, tg_hat, d_gen)

    band_gi_mean = (gi_mean_hat - 0.75, gi_mean_hat + 0.75)
    band_gi_sd = (max(0.2, gi_sd_hat - 0.85), gi_sd_hat + 0.85)

    tier1 = Dict{String, Any}(
        "off_truth_a" => Dict(
            "gi_shape" => pt_a.gi_shape,
            "gi_scale" => pt_a.gi_scale,
            "ip_shape" => pt_a.ip_shape,
            "ip_scale" => pt_a.ip_scale,
            "ll" => ll_a,
        ),
        "off_truth_b" => Dict(
            "gi_shape" => pt_b.gi_shape,
            "gi_scale" => pt_b.gi_scale,
            "ip_shape" => pt_b.ip_shape,
            "ip_scale" => pt_b.ip_scale,
            "ll" => ll_b,
        ),
        "delta_ll" => abs(ll_a - ll_b),
        "abs_tol" => 1.0e-6,
    )

    tier2 = Dict{String, Any}(
        "fixture_id" => "P3_joint_gi_from_si_and_ip",
        "n_incubation" => n_ip,
        "n_serial_pairs" => n_si,
        "true_params" => Dict(
            "gi_family" => "Gamma",
            "gi_shape" => true_ag,
            "gi_scale" => true_tg,
            "gi_mean" => true_ag * true_tg,
            "gi_sd" => sqrt(true_ag) * true_tg,
            "ip_family" => "Gamma",
            "ip_shape" => true_ai,
            "ip_scale" => true_ti,
            "ip_mean" => true_ai * true_ti,
            "ip_sd" => sqrt(true_ai) * true_ti,
            "theoretical_si_sd" => sqrt(true_ag * true_tg^2 + 2.0 * true_ai * true_ti^2),
        ),
        "reference_estimators" => Dict(
            "joint_mle" => Dict(
                "gi_shape" => ag_hat,
                "gi_scale" => tg_hat,
                "gi_mean" => gi_mean_hat,
                "gi_sd" => gi_sd_hat,
                "ip_shape" => ai_hat,
                "ip_scale" => ti_hat,
                "ip_mean" => ip_mean_hat,
                "ip_sd" => ip_sd_hat,
                "ll_at_mle" => -Optim.minimum(res_j),
            ),
        ),
        "gi_handoff" => Dict(
            "gi_source" => "joint_si_incubation_deconvolution",
            "D_gen" => d_gen,
            "g0" => 0.0,
            "lag0_convention" => "left_truncate_lag1_renormalise",
            "gi_pmf_lag1" => gi_pmf,
        ),
        "tier2_bands" => Dict(
            "gi_mean" => [band_gi_mean[1], band_gi_mean[2]],
            "gi_sd" => [band_gi_sd[1], band_gi_sd[2]],
        ),
        "negative_controls" => Dict(
            "naive_si_substitution" => Dict(
                "mean" => naive_mean,
                "sd" => naive_sd,
                "fails_tier2" => !(band_gi_sd[1] <= naive_sd <= band_gi_sd[2]),
            ),
        ),
    )

    manifest_entry = Dict{String, Any}(
        "incubation_csv" => "P3_incubation_cohort.csv",
        "serial_pairs_csv" => "P3_serial_pairs.csv",
        "n_incubation" => n_ip,
        "n_serial_pairs" => n_si,
        "regime" => "joint_si_and_incubation_gi_deconvolution",
        "trigger" => "deriving_gi_from_si_and_incubation",
    )
    return tier1, tier2, manifest_entry
end

"""
    generate_transmission_pairs_fixtures(out_dir::AbstractString = default_fixtures_dir; seed_salt = 0) -> String

Generate the deterministic CSV and JSON canonical fixture suite (`P1`–`P3`) and
`SHA256SUMS` manifest for the `transmission-pairs` skill under `out_dir`.

# Arguments
- `out_dir::AbstractString`: Target fixture root directory. Defaults to `skills/transmission-pairs/assets/fixtures/`.
- `seed_salt::Int = 0`: Optional integer offset added to scenario seeds for release seed rotation.

# Returns
- `String`: Path to the generated `SHA256SUMS` file.

# Examples
```julia
mktempdir() do dir
    sums = EpiAwareSkills.TransmissionPairsFixtures.generate_transmission_pairs_fixtures(dir)
    isfile(sums)
end
```
"""
function generate_transmission_pairs_fixtures(
        out_dir::AbstractString = joinpath(
            something(pkgdir(parentmodule(@__MODULE__)), pwd()),
            "skills",
            "transmission-pairs",
            "assets",
            "fixtures",
        );
        seed_salt::Int = 0,
    )::String
    data_dir = joinpath(out_dir, "data")
    tier1_dir = joinpath(out_dir, "reference", "tier1")
    tier2_dir = joinpath(out_dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(tier1_dir)
    mkpath(tier2_dir)

    t1_p1, t2_p1, m_p1 = _build_p1(data_dir; seed_salt = seed_salt)
    t1_p2, t2_p2, m_p2 = _build_p2(data_dir; seed_salt = seed_salt)
    t1_p3, t2_p3, m_p3 = _build_p3(data_dir; seed_salt = seed_salt)

    _save_json(
        joinpath(data_dir, "manifest.json"),
        Dict{String, Any}(
            "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
            "skill" => "transmission-pairs",
            "version" => "0.1.0",
            "fixtures" => Dict{String, Any}(
                "P1_signed_dic_pairs" => m_p1,
                "P2_ambiguous_multi_infector" => m_p2,
                "P3_joint_gi_from_si_and_ip" => m_p3,
            ),
        ),
    )

    _save_json(
        joinpath(tier1_dir, "tier1_checks.json"),
        Dict{String, Any}(
            "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
            "fixtures" => Dict{String, Any}(
                "P1_signed_dic_pairs" => t1_p1,
                "P2_ambiguous_multi_infector" => t1_p2,
                "P3_joint_gi_from_si_and_ip" => t1_p3,
            ),
        ),
    )

    t2_p1["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    t2_p2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    t2_p3["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    _save_json(joinpath(tier2_dir, "P1_signed_dic_pairs.json"), t2_p1)
    _save_json(joinpath(tier2_dir, "P2_ambiguous_multi_infector.json"), t2_p2)
    _save_json(joinpath(tier2_dir, "P3_joint_gi_from_si_and_ip.json"), t2_p3)

    return parentmodule(@__MODULE__).write_sha256sums(out_dir)
end

end
