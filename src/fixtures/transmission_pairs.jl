# Deterministic generator for `skills/transmission-pairs/assets/fixtures/`.
# Produces three canonical static fixtures (P1 signed double-interval-censored
# pairs, P2 ambiguous multi-infector clusters, P3 joint incubation +
# serial-interval GI deconvolution) with Tier 1 off-truth checks, Tier 2
# reference estimators and negative controls, 1-indexed GI PMF handoff, and
# SHA256SUMS.

@doc raw"""
    TransmissionPairsFixtures

Internal generator for the `transmission-pairs` skill static CSV and JSON
fixture suite under `skills/transmission-pairs/assets/fixtures/`.
"""
module TransmissionPairsFixtures

using CensoredDistributions: double_interval_censored
using Distributions: Gamma, Normal, Uniform, cdf, fit_mle, pdf
using Optim: NelderMead, Optim
using Printf: @printf
using Random: AbstractRNG, MersenneTwister
using Statistics: mean, std

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION, write_sha256sums
using ..FixtureUtils:
    censored_pmf, delta_se, mle_cov, optimize_checked, save_json

const FIXTURE_IDS = (
    "P1_signed_dic_pairs",
    "P2_ambiguous_multi_infector",
    "P3_joint_gi_from_si_and_ip",
)

# ---------------------------------------------------------------------------
# Daily double-interval-censored kernels (CensoredDistributions + P3 CF)
# ---------------------------------------------------------------------------

function _normal_dic_ll(
        agg::AbstractVector{Pair{Int, Int}},
        mu::Real,
        sigma::Real,
    )
    T = promote_type(typeof(mu), typeof(sigma), Float64)
    sigma > zero(sigma) || return T(-Inf)
    d = double_interval_censored(
        Normal(T(mu), T(sigma));
        primary_event = Uniform(0.0, 1.0),
        interval = 1.0,
    )
    total = zero(T)
    for (k, cnt) in agg
        total += cnt * log(max(pdf(d, float(k)), T(1.0e-300)))
    end
    return total
end

function _si_deconv_cf_integrand(
        w::Real,
        k::Real,
        alpha_g::Real,
        theta_g::Real,
        alpha_i::Real,
        theta_i::Real,
    )
    if w == 0
        return one(
            promote_type(
                typeof(w),
                typeof(alpha_g),
                typeof(theta_g),
                typeof(alpha_i),
                typeof(theta_i)
            )
        )
    end
    # Characteristic function of GI ~ Gamma(alpha_g, theta_g): (1 -
    # i*theta_g*w)^(-alpha_g)
    r_g = 1.0 + (theta_g * w)^2
    amp_g = r_g^(-0.5 * alpha_g)
    phase_g = alpha_g * atan(theta_g * w)
    # Characteristic function of IP_2 - IP_1: (1 + (theta_i * w)^2)^(-alpha_i)
    amp_i = (1.0 + (theta_i * w)^2)^(-alpha_i)
    # Daily double-interval-censoring triangular kernel: (sin(w/2)/(w/2))^2
    half_w = 0.5 * w
    sinc_sq = (sin(half_w) / half_w)^2
    return amp_g * amp_i * sinc_sq * cos(phase_g - w * k)
end

@doc raw"""
Exact daily double-interval-censored integer probability `P(s_lower - p_lower == k)`
for `SI = GI + IP_2 - IP_1` with `GI ~ Gamma(alpha_g, theta_g)` and independent
`IP_1, IP_2 ~ Gamma(alpha_i, theta_i)`, evaluated via 1D characteristic-function
Fourier inversion on a fixed composite midpoint grid (200 points on `[0, 12]`).

For unequal Gamma scales (`theta_g != theta_i`), composing
`CensoredDistributions.double_interval_censored` over
`ConvolvedDistributions.difference(convolved(GI, IP), IP)` falls back to
three-level nested numerical quadrature (~35 s per likelihood evaluation), so
this 1D Fourier integral keeps P3 MLE optimisation fast and deterministic.
"""
function _si_deconv_dic_prob(
        k::Integer,
        alpha_g::Real,
        theta_g::Real,
        alpha_i::Real,
        theta_i::Real,
    )
    T = promote_type(
        typeof(alpha_g),
        typeof(theta_g),
        typeof(alpha_i),
        typeof(theta_i),
        Float64
    )
    (
        alpha_g > 0 && theta_g > 0 && alpha_i > 0 && theta_i > 0
    ) || return T(1.0e-300)
    wmax = 12.0
    npts = 200
    h = wmax / npts
    kf = float(k)
    acc = zero(T)
    for j in 1:npts
        w = (j - 0.5) * h
        acc += _si_deconv_cf_integrand(
            w,
            kf,
            alpha_g,
            theta_g,
            alpha_i,
            theta_i
        )
    end
    return max((h / pi) * acc, T(1.0e-300))
end

function _count_map(vals::AbstractVector{<:Integer})::Vector{Pair{Int, Int}}
    counts = Dict{Int, Int}()
    for v in vals
        counts[v] = get(counts, v, 0) + 1
    end
    return sort!(collect(counts); by = first)
end

# ---------------------------------------------------------------------------
# Fixture P1: signed daily double-interval-censored transmission pairs
# ---------------------------------------------------------------------------

function _build_p1(data_dir::AbstractString; rng::AbstractRNG)
    true_mu = 3.2
    true_sd = 3.0
    n_pairs = 260
    d_true = Normal(true_mu, true_sd)
    dic_true = double_interval_censored(
        d_true; primary_event = Uniform(0.0, 1.0), interval = 1.0
    )

    ks = Int[]
    csv_path = joinpath(data_dir, "P1_signed_dic_pairs.csv")
    open(csv_path, "w") do io
        write(
            io,
            "pair_id,p_lower,p_upper,s_lower,s_upper," *
                "direction_confidence,obs_cutoff\n",
        )
        for i in 1:n_pairs
            s_l = round(Int, rand(rng, dic_true))
            push!(ks, s_l)
            @printf(
                io,
                "%d,0.0,1.0,%.1f,%.1f,high,100.0\n",
                i,
                Float64(s_l),
                Float64(s_l + 1)
            )
        end
    end

    agg = _count_map(ks)
    ll_p1(mu, sigma) = _normal_dic_ll(agg, mu, sigma)

    nll(x) = -ll_p1(x[1], exp(x[2]))
    res = optimize_checked(
        nll,
        [mean(ks), log(std(ks))],
        NelderMead(),
        Optim.Options(;
            x_abstol = 1.0e-10,
            f_abstol = 1.0e-12,
            iterations = 4000
        ),
    )
    xhat = Optim.minimizer(res)
    mu_hat = xhat[1]
    sd_hat = exp(xhat[2])
    cov_p1 = mle_cov(nll, xhat)
    se_mu = delta_se(x -> x[1], xhat, cov_p1)
    se_sd = delta_se(x -> exp(x[2]), xhat, cov_p1)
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
    nll_pos(x) = -_normal_dic_ll(agg_pos, x[1], exp(x[2]))
    x_pos = Optim.minimizer(
        optimize_checked(
            nll_pos,
            [mean(pos_ks), log(std(pos_ks))],
            NelderMead(),
            Optim.Options(;
                x_abstol = 1.0e-10,
                f_abstol = 1.0e-12,
                iterations = 4000
            ),
        ),
    )

    rev_ks = Int[abs(k) for k in ks]
    agg_rev = _count_map(rev_ks)
    nll_rev(x) = -_normal_dic_ll(agg_rev, x[1], exp(x[2]))
    x_rev = Optim.minimizer(
        optimize_checked(
            nll_rev,
            [mean(rev_ks), log(std(rev_ks))],
            NelderMead(),
            Optim.Options(;
                x_abstol = 1.0e-10,
                f_abstol = 1.0e-12,
                iterations = 4000
            ),
        ),
    )

    # Midpoint naive ignores double interval censoring and treats integer lag k
    # as exact Normal draw
    d_mid = fit_mle(Normal, Float64.(ks))
    mid_mu = mean(d_mid)
    mid_sd = std(d_mid)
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

function _build_p2(data_dir::AbstractString; rng::AbstractRNG)
    true_shape = 4.0
    true_scale = 1.25
    d_true = Gamma(true_shape, true_scale)
    dic_true = double_interval_censored(
        d_true; primary_event = Uniform(0.0, 1.0), interval = 1.0
    )
    n_high = 90
    n_ambig = 130
    n_total = n_high + n_ambig

    infectees = _ClusterInfectee[]
    csv_path = joinpath(data_dir, "P2_ambiguous_multi_infector.csv")
    row_count = 0
    open(csv_path, "w") do io
        write(
            io,
            "infectee_id,cluster_id,candidate_id,p_lower,p_upper," *
                "s_lower,s_upper,prior_weight,is_high_confidence\n",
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
            true_onset = rand(rng, cand_onsets)
            s_l = true_onset + round(Int, rand(rng, dic_true))
            w = 1.0 / k_cand
            delays = Int[s_l - p_l for p_l in cand_onsets]
            weights = fill(w, k_cand)
            push!(
                infectees,
                (delays = delays, weights = weights, is_high_conf = is_hc)
            )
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

    function _ll_mixture(
            items::AbstractVector{_ClusterInfectee},
            alpha::Real,
            theta::Real,
        )
        T = promote_type(typeof(alpha), typeof(theta), Float64)
        max_d = maximum(maximum(it.delays) for it in items)
        dic = double_interval_censored(
            Gamma(T(alpha), T(theta));
            primary_event = Uniform(0.0, 1.0),
            interval = 1.0,
        )
        cache = T[max(pdf(dic, float(d)), zero(T)) for d in 0:max_d]
        total = zero(T)
        for it in items
            mix = zero(T)
            for (d, w) in zip(it.delays, it.weights)
                if d >= 0
                    mix += w * cache[d + 1]
                end
            end
            total += log(max(mix, T(1.0e-300)))
        end
        return total
    end

    nll_mix(x) = -_ll_mixture(infectees, exp(x[1]), exp(x[2]))
    res_mix = optimize_checked(
        nll_mix,
        [log(3.5), log(1.3)],
        NelderMead(),
        Optim.Options(;
            x_abstol = 1.0e-10,
            f_abstol = 1.0e-12,
            iterations = 4000
        ),
    )
    x_mix = Optim.minimizer(res_mix)
    a_mix = exp(x_mix[1])
    t_mix = exp(x_mix[2])
    mean_mix = a_mix * t_mix
    sd_mix = sqrt(a_mix) * t_mix
    cov_mix = mle_cov(nll_mix, x_mix)
    se_mean_mix = delta_se(x -> exp(x[1]) * exp(x[2]), x_mix, cov_mix)
    se_sd_mix = delta_se(x -> sqrt(exp(x[1])) * exp(x[2]), x_mix, cov_mix)

    # High-confidence-only sensitivity estimator
    hc_items = filter(it -> it.is_high_conf, infectees)
    nll_hc(x) = -_ll_mixture(hc_items, exp(x[1]), exp(x[2]))
    x_hc = Optim.minimizer(
        optimize_checked(
            nll_hc,
            [log(3.5), log(1.3)],
            NelderMead(),
            Optim.Options(;
                x_abstol = 1.0e-10,
                f_abstol = 1.0e-12,
                iterations = 4000
            ),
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
        push!(
            nearest_items,
            (delays = [d_near], weights = [1.0], is_high_conf = it.is_high_conf)
        )
        push!(
            earliest_items,
            (
                delays = [d_early],
                weights = [1.0],
                is_high_conf = it.is_high_conf,
            )
        )
    end
    x_near = Optim.minimizer(
        optimize_checked(
            x -> -_ll_mixture(nearest_items, exp(x[1]), exp(x[2])),
            [log(3.0), log(1.2)],
            NelderMead(),
            Optim.Options(;
                x_abstol = 1.0e-10,
                f_abstol = 1.0e-12,
                iterations = 4000
            ),
        ),
    )
    mean_near = exp(x_near[1]) * exp(x_near[2])
    sd_near = sqrt(exp(x_near[1])) * exp(x_near[2])

    x_early = Optim.minimizer(
        optimize_checked(
            x -> -_ll_mixture(earliest_items, exp(x[1]), exp(x[2])),
            [log(4.0), log(1.5)],
            NelderMead(),
            Optim.Options(;
                x_abstol = 1.0e-10,
                f_abstol = 1.0e-12,
                iterations = 4000
            ),
        ),
    )
    mean_early = exp(x_early[1]) * exp(x_early[2])
    sd_early = sqrt(exp(x_early[1])) * exp(x_early[2])

    band_mean = (mean_mix - 0.65, mean_mix + 0.65)
    band_sd = (sd_mix - 0.55, sd_mix + 0.55)

    tier1 = Dict{String, Any}(
        "off_truth_a" => Dict(
            "shape" => pt_a.shape,
            "scale" => pt_a.scale,
            "ll" => ll_a
        ),
        "off_truth_b" => Dict(
            "shape" => pt_b.shape,
            "scale" => pt_b.scale,
            "ll" => ll_b
        ),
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

function _build_p3(data_dir::AbstractString; rng::AbstractRNG)
    true_ag = 6.25
    true_tg = 0.8
    true_ai = 4.0
    true_ti = 1.25
    d_gi = Gamma(true_ag, true_tg)
    d_ip = Gamma(true_ai, true_ti)
    dic_ip = double_interval_censored(
        d_ip; primary_event = Uniform(0.0, 1.0), interval = 1.0
    )
    n_ip = 600
    n_si = 700

    ip_ks = Int[]
    ip_path = joinpath(data_dir, "P3_incubation_cohort.csv")
    open(ip_path, "w") do io
        write(io, "case_id,p_lower,p_upper,s_lower,s_upper\n")
        for i in 1:n_ip
            s_l = round(Int, rand(rng, dic_ip))
            push!(ip_ks, s_l)
            @printf(
                io,
                "%d,0.0,1.0,%.1f,%.1f\n",
                i,
                Float64(s_l),
                Float64(s_l + 1)
            )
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
            @printf(
                io,
                "%d,0.0,1.0,%.1f,%.1f\n",
                i,
                Float64(s_l),
                Float64(s_l + 1)
            )
        end
    end

    agg_ip = _count_map(ip_ks)
    agg_si = _count_map(si_ks)

    function _ll_ip(alpha_i::Real, theta_i::Real)
        T = promote_type(typeof(alpha_i), typeof(theta_i), Float64)
        dic = double_interval_censored(
            Gamma(T(alpha_i), T(theta_i));
            primary_event = Uniform(0.0, 1.0),
            interval = 1.0,
        )
        total = zero(T)
        for (k, cnt) in agg_ip
            p = max(pdf(dic, float(k)), T(1.0e-300))
            total += cnt * log(p)
        end
        return total
    end

    function _ll_si(
            alpha_g::Real,
            theta_g::Real,
            alpha_i::Real,
            theta_i::Real,
        )
        T = promote_type(
            typeof(alpha_g),
            typeof(theta_g),
            typeof(alpha_i),
            typeof(theta_i),
            Float64
        )
        total = zero(T)
        for (k, cnt) in agg_si
            total += cnt * log(
                _si_deconv_dic_prob(k, alpha_g, theta_g, alpha_i, theta_i)
            )
        end
        return total
    end

    ll_joint(ag, tg, ai, ti) = _ll_ip(ai, ti) + _ll_si(ag, tg, ai, ti)
    nll_joint(x) = -ll_joint(exp(x[1]), exp(x[2]), exp(x[3]), exp(x[4]))

    res_j = optimize_checked(
        nll_joint,
        [log(5.5), log(0.9), log(3.8), log(1.3)],
        NelderMead(),
        Optim.Options(;
            x_abstol = 1.0e-9,
            f_abstol = 1.0e-11,
            iterations = 6000
        ),
    )
    xj = Optim.minimizer(res_j)
    ag_hat, tg_hat, ai_hat, ti_hat = exp(
            xj[1]
        ), exp(xj[2]), exp(xj[3]), exp(xj[4])
    gi_mean_hat = ag_hat * tg_hat
    gi_sd_hat = sqrt(ag_hat) * tg_hat
    ip_mean_hat = ai_hat * ti_hat
    ip_sd_hat = sqrt(ai_hat) * ti_hat

    # Off-truth Tier 1 checks
    pt_a = (gi_shape = 5.0, gi_scale = 0.9, ip_shape = 3.5, ip_scale = 1.3)
    pt_b = (gi_shape = 8.0, gi_scale = 0.75, ip_shape = 4.5, ip_scale = 1.15)
    ll_a = ll_joint(pt_a.gi_shape, pt_a.gi_scale, pt_a.ip_shape, pt_a.ip_scale)
    ll_b = ll_joint(pt_b.gi_shape, pt_b.gi_scale, pt_b.ip_shape, pt_b.ip_scale)

    # Negative control: naive SI substitution (fits double-interval-censored
    # Normal to SI directly as GI)
    nll_si_naive(x) = -_normal_dic_ll(agg_si, x[1], exp(x[2]))
    x_naive = Optim.minimizer(
        optimize_checked(
            nll_si_naive,
            [mean(si_ks), log(std(si_ks))],
            NelderMead(),
            Optim.Options(;
                x_abstol = 1.0e-10,
                f_abstol = 1.0e-12,
                iterations = 4000
            ),
        ),
    )
    naive_mean = x_naive[1]
    naive_sd = exp(x_naive[2])

    d_gen = 20
    gi_pmf = Float64.(censored_pmf(Gamma(ag_hat, tg_hat), d_gen; lag_start = 1))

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
            "theoretical_si_sd" => sqrt(
                true_ag * true_tg^2 + 2.0 * true_ai * true_ti^2
            ),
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

@doc raw"""
    generate(dir::AbstractString; seed_salt::Integer = 0) -> Vector{String}

Generate the deterministic CSV and JSON canonical fixture suite (`P1`–`P3`) and
`SHA256SUMS` manifest for the `transmission-pairs` skill under `dir`.

# Arguments
- `dir::AbstractString`: Target fixture root directory (typically
  `skills/transmission-pairs/assets/fixtures/`).
- `seed_salt::Integer = 0`: Optional integer offset added to scenario seeds for
  release seed rotation.

# Returns
- `Vector{String}`: Written fixture paths with `SHA256SUMS` last.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           files = EpiAwareSkills.TransmissionPairsFixtures.generate(dir)
           endswith(last(files), "SHA256SUMS")
       end
true
```
"""
function generate(dir::AbstractString; seed_salt::Integer = 0)::Vector{String}
    data_dir = joinpath(dir, "data")
    tier1_dir = joinpath(dir, "reference", "tier1")
    tier2_dir = joinpath(dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(tier1_dir)
    mkpath(tier2_dir)

    salt = Int(seed_salt)
    t1_p1, t2_p1, m_p1 = _build_p1(
        data_dir;
        rng = MersenneTwister(20260511 + salt)
    )
    t1_p2, t2_p2, m_p2 = _build_p2(
        data_dir;
        rng = MersenneTwister(20260512 + salt)
    )
    t1_p3, t2_p3, m_p3 = _build_p3(
        data_dir;
        rng = MersenneTwister(20260513 + salt)
    )

    save_json(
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

    save_json(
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
    save_json(joinpath(tier2_dir, "P1_signed_dic_pairs.json"), t2_p1)
    save_json(joinpath(tier2_dir, "P2_ambiguous_multi_infector.json"), t2_p2)
    save_json(joinpath(tier2_dir, "P3_joint_gi_from_si_and_ip.json"), t2_p3)

    written = String[]
    for (root_d, _, files) in walkdir(dir)
        for fname in sort(files)
            fname == "SHA256SUMS" && continue
            push!(written, joinpath(root_d, fname))
        end
    end
    push!(written, write_sha256sums(dir))
    return written
end

end
