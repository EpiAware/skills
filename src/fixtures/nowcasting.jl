"""
    NowcastingFixtures

Deterministic fixture generator and verification helpers for the `nowcasting`
skill canonical reporting-triangle fixtures (`N1`–`N3`).
"""
module NowcastingFixtures

using CensoredDistributions: double_interval_censored
using ComposableRecurrences: Convolution, Derived, Increments, Normalised,
    Primary, Recurrence, Survival, TimeVarying, contributions
using Distributions: Gamma, NegativeBinomial, Poisson, Uniform, logpdf, pdf,
    quantile, rate, shape
using ForwardDiff: ForwardDiff
using Optim: Optim, Brent, LBFGS, optimize
using Random: AbstractRNG, MersenneTwister
using ScoringRules: crps, es, vs
using Statistics: mean

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION

const _WIS_ALPHAS = (
    0.02, 0.05, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9,
)

# Calendar dates starting Monday 2024-01-01 (leap year: Jan=31, Feb=29, Mar=31).
function _iso_date(day_idx::Int)::String
    if day_idx <= 31
        return "2024-01-" * lpad(string(day_idx), 2, '0')
    elseif day_idx <= 60
        return "2024-02-" * lpad(string(day_idx - 31), 2, '0')
    else
        return "2024-03-" * lpad(string(day_idx - 60), 2, '0')
    end
end

function _weekday_name(day_idx::Int)::String
    names = (
        "Monday", "Tuesday", "Wednesday", "Thursday",
        "Friday", "Saturday", "Sunday",
    )
    return names[mod1(day_idx, 7)]
end

function _nb_dist(mu::Real, phi::Real)
    T = promote_type(typeof(mu), typeof(phi), Float64)
    mu_safe = max(T(mu), T(1.0e-9))
    phi_safe = max(T(phi), T(1.0e-4))
    p = phi_safe / (phi_safe + mu_safe)
    return NegativeBinomial(phi_safe, p)
end

function _dic_pmf(dist, D::Int)
    c = double_interval_censored(
        dist;
        primary_event = Uniform(0.0, 1.0),
        upper = Float64(D + 1),
        interval = 1.0,
    )
    w = [pdf(c, l + 0.5) for l in 0:D]
    return w ./ sum(w)
end

_inverse_logit(b::Real, e::Real) = 1.0 / (1.0 + exp(-(b + e)))

function _hazard_delay_operator(
        beta::AbstractVector{Float64}, eta::AbstractVector{Float64}
    )
    hazard = Derived(_inverse_logit, beta, TimeVarying(eta))
    mass = Normalised(Increments(1 - Survival(hazard)))
    return Convolution(TimeVarying(mass, Primary()))
end

function _pmf_to_logit_hazard(w::AbstractVector{Float64})::Vector{Float64}
    D = length(w) - 1
    beta = zeros(Float64, D + 1)
    surv = 1.0
    for d in 0:(D - 1)
        h0 = clamp(w[d + 1] / max(surv, 1.0e-12), 1.0e-6, 1.0 - 1.0e-6)
        beta[d + 1] = log(h0 / (1.0 - h0))
        surv -= w[d + 1]
    end
    beta[D + 1] = 10.0
    return beta
end

function _simulate_triangle_nb(
        expected::AbstractMatrix{Float64}, phi_cell::Real, rng::AbstractRNG
    )::Matrix{Int}
    nrows, ncols = size(expected)
    cells = zeros(Int, nrows, ncols)
    for j in 1:ncols, i in 1:nrows
        cells[i, j] = rand(rng, _nb_dist(expected[i, j], phi_cell))
    end
    return cells
end

_reported_share(delay, tau::Int)::Vector{Float64} = delay'(ones(tau))

function _truncate_triangle(cells::AbstractMatrix{Int}, cutoff::Int)::Matrix{Int}
    D = size(cells, 1) - 1
    trunc = contributions(cells; stop = cutoff)
    obs = fill(-1, D + 1, cutoff)
    for t in 1:cutoff, d in 0:D
        if t + d <= cutoff
            obs[d + 1, t] = round(Int, trunc[d + 1, t])
        end
    end
    return obs
end

function _stationary_conjugate_predictive(
        prior::Gamma, to_date::AbstractVector{Int}, share::AbstractVector{Float64}
    )
    a = shape(prior)
    b = rate(prior)
    return [
        NegativeBinomial(
            a + to_date[t], clamp((b + share[t]) / (b + 1.0), 1.0e-9, 1.0)
        )
            for t in eachindex(to_date, share)
    ]
end

function _fit_stationary_conjugate_baseline(
        obs::AbstractMatrix{Int};
        prior::Gamma = Gamma(1.0, 100.0),
        n_draws::Int = 2000,
        rng::AbstractRNG = MersenneTwister(9050),
    )
    D = size(obs, 1) - 1
    T = size(obs, 2)
    w_hat = _chain_ladder_pmf(obs)
    delay_hat = Convolution(w_hat)
    F_hat = _reported_share(delay_hat, T)
    to_date = _observed_to_date(obs)
    rem_dists = _stationary_conjugate_predictive(prior, to_date, F_hat)
    exact_q05 = Vector{Float64}(undef, T)
    exact_median = Vector{Float64}(undef, T)
    exact_q95 = Vector{Float64}(undef, T)
    draws = zeros(Float64, n_draws, T)
    for t in 1:T
        if T - t >= D
            exact_q05[t] = Float64(to_date[t])
            exact_median[t] = Float64(to_date[t])
            exact_q95[t] = Float64(to_date[t])
            draws[:, t] .= Float64(to_date[t])
        else
            rem = rem_dists[t]
            exact_q05[t] = Float64(to_date[t] + quantile(rem, 0.05))
            exact_median[t] = Float64(to_date[t] + quantile(rem, 0.5))
            exact_q95[t] = Float64(to_date[t] + quantile(rem, 0.95))
            for k in 1:n_draws
                draws[k, t] = to_date[t] + rand(rng, rem)
            end
        end
    end
    return (
        draws = draws,
        F = F_hat,
        w = w_hat,
        prior_shape = shape(prior),
        prior_rate = rate(prior),
        exact_q05 = exact_q05,
        exact_median = exact_median,
        exact_q95 = exact_q95,
    )
end

function _observed_to_date(obs::AbstractMatrix{Int})::Vector{Int}
    T = size(obs, 2)
    out = zeros(Int, T)
    for t in 1:T
        s = 0
        for d in 1:size(obs, 1)
            v = obs[d, t]
            if v >= 0
                s += v
            end
        end
        out[t] = s
    end
    return out
end

function _wis_from_samples(samples::AbstractVector{Float64}, y::Real)::Float64
    K = length(_WIS_ALPHAS)
    m = quantile(samples, 0.5)
    total = 0.5 * abs(y - m)
    for alpha in _WIS_ALPHAS
        l = quantile(samples, alpha / 2)
        u = quantile(samples, 1.0 - alpha / 2)
        disp = u - l
        over = y < l ? (2.0 / alpha) * (l - y) : 0.0
        under = y > u ? (2.0 / alpha) * (y - u) : 0.0
        total += (alpha / 2) * (disp + over + under)
    end
    return total / (K + 0.5)
end

function _chain_ladder_pmf(
        obs::AbstractMatrix{Int};
        row_indices::Union{Nothing, AbstractVector{Int}} = nothing,
    )::Vector{Float64}
    D = size(obs, 1) - 1
    T = size(obs, 2)
    rows = row_indices === nothing ? collect(1:T) : collect(Int, row_indices)
    theta = zeros(Float64, D)
    for d in 1:D
        num = 0.0
        den = 0.0
        for t in rows
            if t + d <= T
                num += obs[d + 1, t]
                for k in 0:(d - 1)
                    den += obs[k + 1, t]
                end
            end
        end
        theta[d] = den > 0.0 ? num / den : 0.0
    end
    cum = ones(Float64, D + 1)
    for d in 1:D
        cum[d + 1] = cum[d] * (1.0 + theta[d])
    end
    cum ./= cum[end]
    pmf = zeros(Float64, D + 1)
    pmf[1] = cum[1]
    for d in 2:(D + 1)
        pmf[d] = cum[d] - cum[d - 1]
    end
    return pmf
end

function _point_nowcast_matrix(
        obs::AbstractMatrix{Int},
        pmf_by_t::AbstractMatrix{Float64};
        raw_ratio::Bool = false,
    )::Matrix{Float64}
    D = size(obs, 1) - 1
    T = size(obs, 2)
    mat = zeros(Float64, D + 1, T)
    for t in 1:T
        max_d = min(D, T - t)
        obs_sum = 0.0
        F_t = 0.0
        for d in 0:max_d
            mat[d + 1, t] = Float64(obs[d + 1, t])
            obs_sum += obs[d + 1, t]
            F_t += pmf_by_t[d + 1, t]
        end
        F_t = max(F_t, 1.0e-6)
        n_hat = raw_ratio ? (obs_sum / F_t) : ((obs_sum + 1.0 - F_t) / F_t)
        for d in (max_d + 1):D
            mat[d + 1, t] = pmf_by_t[d + 1, t] * n_hat
        end
    end
    return mat
end

function _fit_chain_ladder_nb(
        obs::AbstractMatrix{Int};
        window::Union{Nothing, Int} = nothing,
        stratify_dow::Bool = false,
        pooled_phi::Bool = false,
        raw_ratio::Bool = false,
        M::Int = 14,
        n_draws::Int = 2000,
        rng::AbstractRNG = MersenneTwister(999),
    )
    D = size(obs, 1) - 1
    T = size(obs, 2)
    function make_pmf_matrix(sub_obs::AbstractMatrix{Int})::Matrix{Float64}
        sub_T = size(sub_obs, 2)
        t0 = window === nothing ? 1 : max(1, sub_T - window + 1)
        P = zeros(Float64, D + 1, sub_T)
        if stratify_dow
            for dow in 1:7
                rows = Int[t for t in t0:sub_T if mod1(t, 7) == dow]
                p = _chain_ladder_pmf(sub_obs; row_indices = rows)
                for t in 1:sub_T
                    if mod1(t, 7) == dow
                        P[:, t] .= p
                    end
                end
            end
        else
            p = _chain_ladder_pmf(sub_obs; row_indices = collect(t0:sub_T))
            for t in 1:sub_T
                P[:, t] .= p
            end
        end
        return P
    end

    P_now = make_pmf_matrix(obs)
    pt_now = _point_nowcast_matrix(obs, P_now; raw_ratio = raw_ratio)

    M_eff = min(M, T - D - 7)
    pairs_by_h = [Tuple{Float64, Int}[] for _ in 0:(D - 1)]
    for s_star in (T - M_eff):(T - 1)
        sub_obs = fill(-1, D + 1, s_star)
        for t in 1:s_star, d in 0:D
            if t + d <= s_star
                sub_obs[d + 1, t] = obs[d + 1, t]
            end
        end
        P_s = make_pmf_matrix(sub_obs)
        pt_s = _point_nowcast_matrix(sub_obs, P_s; raw_ratio = raw_ratio)
        for h in 0:(D - 1)
            t = s_star - h
            t < 1 && continue
            d_hi = min(D, T - t)
            d_hi <= h && continue
            pred_rem = sum(@view(pt_s[(h + 2):(d_hi + 1), t]))
            obs_rem = sum(@view(obs[(h + 2):(d_hi + 1), t]))
            if pred_rem > 1.0e-6
                push!(pairs_by_h[h + 1], (pred_rem, obs_rem))
            end
        end
    end

    phis = zeros(Float64, D)
    if pooled_phi
        all_pts = reduce(vcat, pairs_by_h)
        res = optimize(
            lp -> begin
                phi = exp(lp)
                val = 0.01 * (lp - 2.0)^2
                for (mu, y) in all_pts
                    val -= logpdf(_nb_dist(mu, phi), y)
                end
                return val
            end,
            -3.0,
            6.0,
            Brent(),
        )
        fill!(phis, exp(Optim.minimizer(res)))
    else
        for h in 0:(D - 1)
            pts = pairs_by_h[h + 1]
            if length(pts) < 6
                pts = reduce(vcat, pairs_by_h[max(1, h):min(D, h + 2)])
            end
            res = optimize(
                lp -> begin
                    phi = exp(lp)
                    val = 0.01 * (lp - 2.0)^2
                    for (mu, y) in pts
                        val -= logpdf(_nb_dist(mu, phi), y)
                    end
                    return val
                end,
                -3.0,
                6.0,
                Brent(),
            )
            phis[h + 1] = exp(Optim.minimizer(res))
        end
    end

    to_date = _observed_to_date(obs)
    draws = zeros(Float64, n_draws, T)
    for t in 1:T
        h = T - t
        if h >= D
            draws[:, t] .= Float64(to_date[t])
        else
            pred_miss = sum(@view(pt_now[(h + 2):(D + 1), t]))
            d_nb = _nb_dist(pred_miss, phis[h + 1])
            for k in 1:n_draws
                draws[k, t] = to_date[t] + rand(rng, d_nb)
            end
        end
    end
    F_est = Float64[sum(@view(P_now[1:min(D + 1, T - t + 1), t])) for t in 1:T]
    return (draws = draws, F = F_est)
end

function _fit_unconditioned_raw_delay(
        obs::AbstractMatrix{Int};
        n_draws::Int = 2000,
        rng::AbstractRNG = MersenneTwister(998),
    )
    D = size(obs, 1) - 1
    T = size(obs, 2)
    col_sums = zeros(Float64, D + 1)
    for d in 0:D, t in 1:T
        if obs[d + 1, t] >= 0
            col_sums[d + 1] += obs[d + 1, t]
        end
    end
    pmf = col_sums ./ sum(col_sums)
    P = repeat(pmf, 1, T)
    pt = _point_nowcast_matrix(obs, P)
    to_date = _observed_to_date(obs)
    draws = zeros(Float64, n_draws, T)
    for t in 1:T
        h = T - t
        if h >= D
            draws[:, t] .= Float64(to_date[t])
        else
            pred_miss = sum(@view(pt[(h + 2):(D + 1), t]))
            d_nb = _nb_dist(pred_miss, 10.0)
            for k in 1:n_draws
                draws[k, t] = to_date[t] + rand(rng, d_nb)
            end
        end
    end
    F_est = Float64[sum(@view(P[1:min(D + 1, T - t + 1), t])) for t in 1:T]
    return (draws = draws, F = F_est)
end

function _fit_poisson_only(
        obs::AbstractMatrix{Int};
        n_draws::Int = 2000,
        rng::AbstractRNG = MersenneTwister(997),
    )
    D = size(obs, 1) - 1
    T = size(obs, 2)
    pmf = _chain_ladder_pmf(obs)
    P = repeat(pmf, 1, T)
    pt = _point_nowcast_matrix(obs, P)
    to_date = _observed_to_date(obs)
    draws = zeros(Float64, n_draws, T)
    for t in 1:T
        h = T - t
        if h >= D
            draws[:, t] .= Float64(to_date[t])
        else
            pred_miss = max(sum(@view(pt[(h + 2):(D + 1), t])), 1.0e-6)
            d_pois = Poisson(pred_miss)
            for k in 1:n_draws
                draws[k, t] = to_date[t] + rand(rng, d_pois)
            end
        end
    end
    F_est = Float64[sum(@view(P[1:min(D + 1, T - t + 1), t])) for t in 1:T]
    return (draws = draws, F = F_est)
end

function _sample_nb_joint_draws(
        lam_hat::AbstractVector{Float64},
        P_hat::AbstractMatrix{Float64},
        phi_hat::Float64,
        to_date::AbstractVector{Int},
        n_draws::Int,
        rng::AbstractRNG,
    )::Matrix{Float64}
    D = size(P_hat, 1) - 1
    T = length(lam_hat)
    se_log_lam = zeros(Float64, T)
    for t in 1:T
        max_d = min(D, T - t)
        info = 0.0
        for d in 0:max_d
            mu = lam_hat[t] * P_hat[d + 1, t]
            info += mu * phi_hat / (phi_hat + mu)
        end
        se_log_lam[t] = 1.0 / sqrt(info + 1.0 / (0.15^2))
    end
    draws = zeros(Float64, n_draws, T)
    for t in 1:T
        h = T - t
        if h >= D
            draws[:, t] .= Float64(to_date[t])
        else
            for k in 1:n_draws
                lam_k = lam_hat[t] * exp(se_log_lam[t] * randn(rng))
                rem = 0
                for d in (h + 1):D
                    rem += rand(rng, _nb_dist(lam_k * P_hat[d + 1, t], phi_hat))
                end
                draws[k, t] = to_date[t] + rem
            end
        end
    end
    return draws
end

function _fit_joint_nb_stationary(
        obs::AbstractMatrix{Int};
        n_draws::Int = 2000,
        rng::AbstractRNG = MersenneTwister(996),
    )
    D = size(obs, 1) - 1
    T = size(obs, 2)
    to_date = _observed_to_date(obs)
    pmf0 = _chain_ladder_pmf(obs)
    init_lam = Float64[
        max(to_date[t] / max(sum(pmf0[1:min(D + 1, T - t + 1)]), 0.05), 5.0)
            for t in 1:T
    ]
    x0 = vcat(log.(init_lam), [log(1.2), log(3.5), log(3.0)])
    sigma_rw2 = 0.06

    function neg_log_post(x::Vector{Float64})::Float64
        log_lam = @view x[1:T]
        shape_d = exp(x[T + 1])
        scale_d = exp(x[T + 2])
        phi = exp(x[T + 3])
        if shape_d < 0.2 || shape_d > 30.0 || scale_d < 0.1 || scale_d > 30.0 ||
                phi < 0.1 || phi > 200.0 || any(l -> l < -5.0 || l > 12.0, log_lam)
            return 1.0e12
        end
        w = _dic_pmf(Gamma(shape_d, scale_d), D)
        nll = 0.0
        for t in 1:T
            lam_t = exp(log_lam[t])
            max_d = min(D, T - t)
            for d in 0:max_d
                nll -= logpdf(_nb_dist(lam_t * w[d + 1], phi), obs[d + 1, t])
            end
        end
        for t in 3:T
            dd = log_lam[t] - 2.0 * log_lam[t - 1] + log_lam[t - 2]
            nll += 0.5 * (dd / sigma_rw2)^2
        end
        nll += 0.5 * ((x[T + 1] - log(1.5)) / 1.0)^2
        nll += 0.5 * ((x[T + 2] - log(3.0)) / 1.0)^2
        nll += 0.5 * ((x[T + 3] - log(5.0)) / 1.5)^2
        return nll
    end

    res = optimize(
        neg_log_post, x0, LBFGS(), Optim.Options(iterations = 250, g_tol = 1.0e-4)
    )
    xhat = Optim.minimizer(res)
    lam_hat = exp.(xhat[1:T])
    w_hat = _dic_pmf(Gamma(exp(xhat[T + 1]), exp(xhat[T + 2])), D)
    P_hat = repeat(w_hat, 1, T)
    phi_hat = exp(xhat[T + 3])
    draws = _sample_nb_joint_draws(lam_hat, P_hat, phi_hat, to_date, n_draws, rng)
    F_est = Float64[sum(w_hat[1:min(D + 1, T - t + 1)]) for t in 1:T]
    return (draws = draws, F = F_est)
end

function _fit_joint_nb_dow(
        obs::AbstractMatrix{Int};
        n_draws::Int = 2000,
        rng::AbstractRNG = MersenneTwister(995),
    )
    D = size(obs, 1) - 1
    T = size(obs, 2)
    to_date = _observed_to_date(obs)
    init_lam = Float64[max(Float64(to_date[t]), 20.0) for t in 1:T]
    x0 = vcat(log.(init_lam), [log(1.2), log(3.0)], zeros(6), [log(3.0)])
    sigma_rw2 = 0.06

    function build_P(shape_d::Float64, scale_d::Float64, eta6::AbstractVector{Float64})
        beta = _pmf_to_logit_hazard(_dic_pmf(Gamma(shape_d, scale_d), D))
        eta_full = zeros(Float64, T + D)
        for s in 1:(T + D)
            dow = mod1(s, 7)
            eta_full[s] = dow == 1 ? 0.0 : eta6[dow - 1]
        end
        op = _hazard_delay_operator(beta, eta_full)
        return contributions(op, ones(T); indexing = Primary(), stop = T + D)
    end

    function neg_log_post(x::Vector{Float64})::Float64
        log_lam = @view x[1:T]
        shape_d = exp(x[T + 1])
        scale_d = exp(x[T + 2])
        eta6 = @view x[(T + 3):(T + 8)]
        phi = exp(x[T + 9])
        if shape_d < 0.2 || shape_d > 30.0 || scale_d < 0.1 || scale_d > 30.0 ||
                phi < 0.1 || phi > 200.0 || any(l -> l < -5.0 || l > 12.0, log_lam) ||
                any(e -> abs(e) > 8.0, eta6)
            return 1.0e12
        end
        P = build_P(shape_d, scale_d, eta6)
        nll = 0.0
        for t in 1:T
            lam_t = exp(log_lam[t])
            max_d = min(D, T - t)
            for d in 0:max_d
                nll -= logpdf(_nb_dist(lam_t * P[d + 1, t], phi), obs[d + 1, t])
            end
        end
        for t in 3:T
            dd = log_lam[t] - 2.0 * log_lam[t - 1] + log_lam[t - 2]
            nll += 0.5 * (dd / sigma_rw2)^2
        end
        nll += 0.5 * ((x[T + 1] - log(1.5)) / 1.0)^2
        nll += 0.5 * ((x[T + 2] - log(3.0)) / 1.0)^2
        nll += 0.5 * sum(eta6 .^ 2) / 4.0
        nll += 0.5 * ((x[T + 9] - log(5.0)) / 1.5)^2
        return nll
    end

    res = optimize(
        neg_log_post, x0, LBFGS(), Optim.Options(iterations = 250, g_tol = 1.0e-4)
    )
    xhat = Optim.minimizer(res)
    lam_hat = exp.(xhat[1:T])
    P_hat = build_P(exp(xhat[T + 1]), exp(xhat[T + 2]), xhat[(T + 3):(T + 8)])
    phi_hat = exp(xhat[T + 9])
    draws = _sample_nb_joint_draws(lam_hat, P_hat, phi_hat, to_date, n_draws, rng)
    F_est = Float64[sum(@view(P_hat[1:min(D + 1, T - t + 1), t])) for t in 1:T]
    return (draws = draws, F = F_est)
end

function _fit_joint_nb_timevarying(
        obs::AbstractMatrix{Int};
        n_draws::Int = 2000,
        rng::AbstractRNG = MersenneTwister(994),
    )
    D = size(obs, 1) - 1
    T = size(obs, 2)
    to_date = _observed_to_date(obs)
    n_weeks = cld(T, 7)
    x0 = vcat(
        log.(max.(Float64.(to_date), 20.0)),
        fill(log(2.5), n_weeks),
        [log(1.1), log(3.0)],
    )
    sigma_rw2 = 0.06
    sigma_scale = 0.35

    function build_week_pmfs(
            log_scale_wk::AbstractVector{Float64}, shape_d::Float64
        )::Matrix{Float64}
        wk_mat = zeros(Float64, D + 1, n_weeks)
        for w in 1:n_weeks
            wk_mat[:, w] .= _dic_pmf(Gamma(shape_d, exp(log_scale_wk[w])), D)
        end
        return wk_mat
    end

    function neg_log_post(x::Vector{Float64})::Float64
        log_lam = @view x[1:T]
        log_scale_wk = @view x[(T + 1):(T + n_weeks)]
        shape_d = exp(x[T + n_weeks + 1])
        phi = exp(x[T + n_weeks + 2])
        if shape_d < 0.2 || shape_d > 30.0 ||
                any(s -> s < -2.0 || s > 3.5, log_scale_wk) ||
                phi < 0.1 || phi > 200.0 || any(l -> l < -5.0 || l > 12.0, log_lam)
            return 1.0e12
        end
        wk_pmfs = build_week_pmfs(log_scale_wk, shape_d)
        nll = 0.0
        for t in 1:T
            wk = cld(t, 7)
            lam_t = exp(log_lam[t])
            max_d = min(D, T - t)
            for d in 0:max_d
                nll -= logpdf(_nb_dist(lam_t * wk_pmfs[d + 1, wk], phi), obs[d + 1, t])
            end
        end
        for t in 3:T
            dd = log_lam[t] - 2.0 * log_lam[t - 1] + log_lam[t - 2]
            nll += 0.5 * (dd / sigma_rw2)^2
        end
        for w in 2:n_weeks
            nll += 0.5 * ((log_scale_wk[w] - log_scale_wk[w - 1]) / sigma_scale)^2
        end
        nll += 0.5 * ((log_scale_wk[1] - log(2.0)) / 1.5)^2
        nll += 0.5 * ((x[T + n_weeks + 1] - log(1.2)) / 1.0)^2
        nll += 0.5 * ((x[T + n_weeks + 2] - log(5.0)) / 1.5)^2
        return nll
    end

    res = optimize(
        neg_log_post, x0, LBFGS(), Optim.Options(iterations = 250, g_tol = 1.0e-4)
    )
    xhat = Optim.minimizer(res)
    lam_hat = exp.(xhat[1:T])
    W_wk = build_week_pmfs(xhat[(T + 1):(T + n_weeks)], exp(xhat[T + n_weeks + 1]))
    P_hat = reduce(hcat, [W_wk[:, cld(t, 7)] for t in 1:T])
    phi_hat = exp(xhat[T + n_weeks + 2])
    draws = _sample_nb_joint_draws(lam_hat, P_hat, phi_hat, to_date, n_draws, rng)
    F_est = Float64[sum(@view(P_hat[1:min(D + 1, T - t + 1), t])) for t in 1:T]
    return (draws = draws, F = F_est)
end

function _fit_gam_nb(
        obs::AbstractMatrix{Int};
        mode::Symbol = :stationary,
        n_draws::Int = 2000,
        rng::AbstractRNG = MersenneTwister(993),
    )
    D = size(obs, 1) - 1
    T_full = size(obs, 2)
    t_start = mode == :window28 ? max(1, T_full - 27) : 1
    sub = obs[:, t_start:T_full]
    T = size(sub, 2)
    to_date_full = _observed_to_date(obs)
    to_date = to_date_full[t_start:T_full]

    n_dow = mode == :dow ? 6 : 0
    pmf0 = _chain_ladder_pmf(sub)
    beta0 = Float64[
        log(max(pmf0[d + 1], 1.0e-4) / max(pmf0[1], 1.0e-4)) for d in 1:D
    ]
    init_lam = Float64[
        max(to_date[t] / max(sum(pmf0[1:min(D + 1, T - t + 1)]), 0.05), 5.0)
            for t in 1:T
    ]
    x0 = vcat(log.(init_lam), beta0, zeros(n_dow), [log(3.0)])
    sigma_rw2 = 0.06
    sigma_beta_rw = 0.8

    function cell_weights(
            beta_d::AbstractVector{Float64}, gamma6::AbstractVector{Float64}
        )::Matrix{Float64}
        P = zeros(Float64, D + 1, T)
        raw = zeros(Float64, D + 1)
        for t in 1:T
            raw[1] = 0.0
            for d in 1:D
                raw[d + 1] = beta_d[d]
            end
            if mode == :dow
                for d in 0:D
                    dow = mod1((t_start + t - 1) + d, 7)
                    if dow > 1
                        raw[d + 1] += gamma6[dow - 1]
                    end
                end
            end
            m = maximum(raw)
            ex = exp.(raw .- m)
            P[:, t] .= ex ./ sum(ex)
        end
        return P
    end

    function neg_log_post(x::Vector{Float64})::Float64
        log_lam = @view x[1:T]
        beta_d = @view x[(T + 1):(T + D)]
        gamma6 = n_dow > 0 ? @view(x[(T + D + 1):(T + D + 6)]) : Float64[]
        phi = exp(x[end])
        if phi < 0.1 || phi > 200.0 || any(b -> abs(b) > 12.0, beta_d) ||
                any(l -> l < -5.0 || l > 12.0, log_lam) ||
                any(g -> abs(g) > 10.0, gamma6)
            return 1.0e12
        end
        P = cell_weights(beta_d, gamma6)
        nll = 0.0
        for t in 1:T
            lam_t = exp(log_lam[t])
            max_d = min(D, T - t)
            for d in 0:max_d
                nll -= logpdf(_nb_dist(lam_t * P[d + 1, t], phi), sub[d + 1, t])
            end
        end
        for t in 3:T
            dd = log_lam[t] - 2.0 * log_lam[t - 1] + log_lam[t - 2]
            nll += 0.5 * (dd / sigma_rw2)^2
        end
        for d in 2:D
            nll += 0.5 * ((beta_d[d] - beta_d[d - 1]) / sigma_beta_rw)^2
        end
        nll += 0.5 * (beta_d[1] / 2.0)^2
        if n_dow > 0
            nll += 0.5 * sum(gamma6 .^ 2) / 4.0
        end
        nll += 0.5 * ((x[end] - log(5.0)) / 1.5)^2
        return nll
    end

    res = optimize(
        neg_log_post, x0, LBFGS(), Optim.Options(iterations = 250, g_tol = 1.0e-4)
    )
    xhat = Optim.minimizer(res)
    lam_hat = exp.(xhat[1:T])
    beta_hat = xhat[(T + 1):(T + D)]
    gamma_hat = n_dow > 0 ? xhat[(T + D + 1):(T + D + 6)] : Float64[]
    P_hat = cell_weights(beta_hat, gamma_hat)
    phi_hat = exp(xhat[end])
    sub_draws = _sample_nb_joint_draws(
        lam_hat, P_hat, phi_hat, to_date, n_draws, rng
    )

    draws = zeros(Float64, n_draws, T_full)
    for t_f in 1:T_full
        draws[:, t_f] .= Float64(to_date_full[t_f])
    end
    F_full = ones(Float64, T_full)
    for t in 1:T
        t_f = t_start + t - 1
        draws[:, t_f] .= sub_draws[:, t]
        F_full[t_f] = sum(@view(P_hat[1:min(D + 1, T - t + 1), t]))
    end
    return (draws = draws, F = F_full)
end

function _score_summary(
        draws::AbstractMatrix{Float64},
        eventual::AbstractVector{Int},
        to_date::AbstractVector{Int},
        active_days::UnitRange{Int},
        F_est::Union{Nothing, AbstractVector{Float64}},
        F_true::AbstractVector{Float64},
    )::Dict{String, Any}
    sr_crps = Float64[
        crps(collect(@view(draws[:, t])), Float64(eventual[t]))
            for t in active_days
    ]
    log1p_crps = Float64[
        crps(log1p.(collect(@view(draws[:, t]))), log1p(Float64(eventual[t])))
            for t in active_days
    ]
    wis_vals = Float64[
        _wis_from_samples(collect(@view(draws[:, t])), eventual[t])
            for t in active_days
    ]
    log1p_wis_vals = Float64[
        _wis_from_samples(log1p.(collect(@view(draws[:, t]))), log1p(Float64(eventual[t])))
            for t in active_days
    ]

    X_active = permutedims(draws[:, active_days])
    y_active = Float64.(eventual[active_days])
    energy = es(X_active, y_active)
    energy_log1p = es(log1p.(X_active), log1p.(y_active))
    variogram = vs(X_active, y_active)
    variogram_log1p = vs(log1p.(X_active), log1p.(y_active))

    meds = Float64[quantile(@view(draws[:, t]), 0.5) for t in active_days]
    q05 = Float64[quantile(@view(draws[:, t]), 0.05) for t in active_days]
    q25 = Float64[quantile(@view(draws[:, t]), 0.25) for t in active_days]
    q75 = Float64[quantile(@view(draws[:, t]), 0.75) for t in active_days]
    q95 = Float64[quantile(@view(draws[:, t]), 0.95) for t in active_days]
    truth = eventual[active_days]

    n_active = length(active_days)
    covered_90_days = sum((q05 .<= truth) .& (truth .<= q95))
    cov50 = mean((q25 .<= truth) .& (truth .<= q75))
    cov90 = covered_90_days / n_active
    rel_mae = mean(abs.(meds .- truth)) / mean(truth)
    rel_bias = mean(meds .- truth) / mean(truth)
    mean_width90 = mean(q95 .- q05)
    min_margin_above_obs = minimum(q05 .- to_date[active_days])
    implied_F = Float64.(to_date[active_days]) ./ max.(meds, 1.0)
    mean_implied_err = mean(implied_F .- F_true[active_days])

    out = Dict{String, Any}(
        "mean_wis" => mean(wis_vals),
        "mean_log1p_wis" => mean(log1p_wis_vals),
        "mean_crps" => mean(sr_crps),
        "mean_log1p_crps" => mean(log1p_crps),
        "energy_score" => energy,
        "energy_score_log1p" => energy_log1p,
        "variogram_score" => variogram,
        "variogram_score_log1p" => variogram_log1p,
        "coverage_50" => cov50,
        "coverage_90" => cov90,
        "covered_90_days" => covered_90_days,
        "n_active_days" => n_active,
        "rel_mae" => rel_mae,
        "rel_bias" => rel_bias,
        "mean_width_90" => mean_width90,
        "min_q05_minus_observed" => min_margin_above_obs,
        "mean_implied_completeness_err" => mean_implied_err,
        "active_median" => meds,
        "active_q05" => q05,
        "active_q95" => q95,
    )
    if F_est !== nothing
        out["max_abs_completeness_err"] = maximum(
            abs.(F_est[active_days] .- F_true[active_days])
        )
        out["active_completeness_est"] = F_est[active_days]
    end
    return out
end

function passes_tier2(
        summary::AbstractDict{String, Any},
        rules::AbstractDict{String, Any};
        check_explicit_F::Bool = true,
        baseline::Union{Nothing, AbstractDict{String, Any}} = nothing,
    )::Bool
    mono = Float64(summary["min_q05_minus_observed"]) >= -1.0e-9
    wis_ok = Float64(summary["mean_wis"]) <= Float64(rules["max_mean_wis"])
    cov_ok = Int(summary["covered_90_days"]) >= Int(rules["min_covered_days"])
    w = Float64(summary["mean_width_90"])
    w_ok = (w >= Float64(rules["interval_90_width_min"])) &&
        (w <= Float64(rules["interval_90_width_max"]))
    bias_ok = abs(Float64(summary["rel_bias"])) <= Float64(rules["max_abs_rel_bias"])
    imp_ok = abs(Float64(summary["mean_implied_completeness_err"])) <=
        Float64(rules["max_abs_mean_implied_completeness_err"])
    df_ok = if check_explicit_F && haskey(summary, "max_abs_completeness_err")
        Float64(summary["max_abs_completeness_err"]) <=
            Float64(rules["max_abs_completeness_err"])
    else
        true
    end
    rel_ok = if baseline !== nothing
        rel_wis_ok = if haskey(rules, "max_rel_mean_wis")
            Float64(summary["mean_wis"]) / Float64(baseline["mean_wis"]) <=
                Float64(rules["max_rel_mean_wis"])
        else
            true
        end
        rel_crps_ok = if haskey(rules, "max_rel_mean_crps")
            Float64(summary["mean_crps"]) / Float64(baseline["mean_crps"]) <=
                Float64(rules["max_rel_mean_crps"])
        else
            true
        end
        rel_es_ok = if haskey(rules, "max_rel_energy_score")
            Float64(summary["energy_score"]) / Float64(baseline["energy_score"]) <=
                Float64(rules["max_rel_energy_score"])
        else
            true
        end
        rel_wis_ok && rel_crps_ok && rel_es_ok
    else
        true
    end
    return mono && wis_ok && cov_ok && w_ok && bias_ok && imp_ok && df_ok && rel_ok
end

function _write_triangle_csv(path::AbstractString, obs::AbstractMatrix{Int})
    D = size(obs, 1) - 1
    T = size(obs, 2)
    open(path, "w") do io
        println(io, "reference_date,report_date,delay,count")
        for t in 1:T
            ref_d = _iso_date(t)
            max_d = min(D, T - t)
            for d in 0:max_d
                rep_d = _iso_date(t + d)
                println(io, "$(ref_d),$(rep_d),$(d),$(obs[d + 1, t])")
            end
        end
    end
    return nothing
end

function _build_tier1_checks(obs_n1::AbstractMatrix{Int})::Dict{String, Any}
    D = 14
    T1 = size(obs_n1, 2)

    w_a = _dic_pmf(Gamma(2.0, 2.5), D)
    F_a_by_h = reverse(Convolution(w_a)'(ones(D + 1)))

    beta_b = _pmf_to_logit_hazard(_dic_pmf(Gamma(1.5, 2.0), D))
    T_b = 21
    eta_b = Float64[mod1(s, 7) >= 6 ? -1.0 : 0.0 for s in 1:(T_b + D)]
    op_b = _hazard_delay_operator(beta_b, eta_b)
    F_b = op_b'(ones(T_b))

    T_c = 20
    scale_c = Float64[1.5 + 0.1 * (t - 1) for t in 1:(T_c + D)]
    W_c = reduce(hcat, [_dic_pmf(Gamma(1.5, scale_c[t]), D) for t in 1:(T_c + D)])
    op_c = Convolution(TimeVarying(W_c, Primary()))
    F_c = op_c'(ones(T_c))

    toy_obs = [
        40 50 60 80 100
        30 35 45 60 -1
        20 25 30 -1 -1
        10 15 -1 -1 -1
    ]
    toy_pmf = _chain_ladder_pmf(toy_obs)
    toy_raw = Float64[sum(max(toy_obs[d + 1, t], 0) for t in 1:5) for d in 0:3]
    toy_raw_pmf = toy_raw ./ sum(toy_raw)

    conj_prior = Gamma(1.0, 100.0)
    conj_obs = Int[80, 65, 50, 30, 10]
    conj_F = Float64[0.85, 0.72, 0.55, 0.35, 0.15]
    conj_rem = _stationary_conjugate_predictive(conj_prior, conj_obs, conj_F)
    conj_q05 = Float64[conj_obs[i] + quantile(conj_rem[i], 0.05) for i in eachindex(conj_obs)]
    conj_q50 = Float64[conj_obs[i] + quantile(conj_rem[i], 0.5) for i in eachindex(conj_obs)]
    conj_q95 = Float64[conj_obs[i] + quantile(conj_rem[i], 0.95) for i in eachindex(conj_obs)]

    pts = (
        (name = "theta_a", lam = 80.0, shape = 2.0, scale = 2.5, phi = 5.0),
        (name = "theta_b", lam = 120.0, shape = 1.5, scale = 3.0, phi = 3.0),
        (name = "theta_c", lam = 60.0, shape = 2.5, scale = 1.8, phi = 8.0),
    )
    ll_pois = Float64[]
    ll_nb = Float64[]
    grads_pois = Vector{Float64}[]
    grads_nb = Vector{Float64}[]
    n_obs_cells = sum(min(D, T1 - t) + 1 for t in 1:T1)
    function _triangle_pois_ll(theta::AbstractVector)
        lam, sh, sc = theta[1], theta[2], theta[3]
        w = _dic_pmf(Gamma(sh, sc), D)
        lp = zero(eltype(theta))
        for t in 1:T1
            max_d = min(D, T1 - t)
            for d in 0:max_d
                lp += logpdf(Poisson(lam * w[d + 1]), obs_n1[d + 1, t])
            end
        end
        return lp
    end
    function _triangle_nb_ll(theta::AbstractVector)
        lam, sh, sc, phi = theta[1], theta[2], theta[3], theta[4]
        w = _dic_pmf(Gamma(sh, sc), D)
        lnb = zero(eltype(theta))
        for t in 1:T1
            max_d = min(D, T1 - t)
            for d in 0:max_d
                lnb += logpdf(_nb_dist(lam * w[d + 1], phi), obs_n1[d + 1, t])
            end
        end
        return lnb
    end
    for p in pts
        theta_p = Float64[p.lam, p.shape, p.scale]
        theta_nb = Float64[p.lam, p.shape, p.scale, p.phi]
        push!(ll_pois, Float64(_triangle_pois_ll(theta_p)))
        push!(ll_nb, Float64(_triangle_nb_ll(theta_nb)))
        push!(grads_pois, Float64.(ForwardDiff.gradient(_triangle_pois_ll, theta_p)))
        push!(grads_nb, Float64.(ForwardDiff.gradient(_triangle_nb_ll, theta_nb)))
    end

    return Dict{String, Any}(
        "note" => "All Tier 1 checks use off-truth specifications; zero fixture truth is leaked.",
        "tier1a_completeness" => Dict{String, Any}(
            "stationary_off_truth" => Dict{String, Any}(
                "description" => "DIC Gamma(shape=2.0, scale=2.5) truncated and renormalised on [0, D] with D=14 (upper=15.0).",
                "max_delay_D" => D,
                "pmf_d0_to_D" => w_a,
                "completeness_by_horizon_0_to_D" => F_a_by_h,
                "atol" => 1.0e-6,
            ),
            "report_dow_hazard_off_truth" => Dict{String, Any}(
                "description" => "Logit hazard beta_d from Gamma(1.5, 2.0) DIC (beta_D=10.0) + weekend report-date shift eta=-1.0 on ISO weekdays 6,7; T=21 ending Sunday.",
                "beta_d0_to_D" => beta_b,
                "eta_weekend" => -1.0,
                "T" => T_b,
                "max_delay_D" => D,
                "completeness_last_7_days_mon_to_sun" => F_b[(T_b - 6):T_b],
                "atol" => 1.0e-6,
            ),
            "reference_time_varying_off_truth" => Dict{String, Any}(
                "description" => "Primary-indexed Gamma(1.5, 1.5 + 0.1*(t-1)) DIC truncated to D=14 over T=20.",
                "T" => T_c,
                "max_delay_D" => D,
                "completeness_last_8_days" => F_c[(T_c - 7):T_c],
                "atol" => 1.0e-6,
            ),
            "conditioned_chain_ladder_toy" => Dict{String, Any}(
                "description" => "5x4 deterministic reporting triangle (rows t=1..5, cols d=0..3, null for t+d>5).",
                "rows_t1_to_t5" => Any[
                    Any[40, 30, 20, 10],
                    Any[50, 35, 25, 15],
                    Any[60, 45, 30, nothing],
                    Any[80, 60, nothing, nothing],
                    Any[100, nothing, nothing, nothing],
                ],
                "exact_conditioned_pmf" => toy_pmf,
                "buggy_raw_colsum_pmf" => toy_raw_pmf,
                "atol" => 1.0e-6,
            ),
            "stationary_conjugate_off_truth" => Dict{String, Any}(
                "description" => "Exact Gamma(alpha=1, beta=0.01)-Poisson conjugate posterior predictive remaining counts N_s - N_s(tau) ~ NegativeBinomial(alpha + N_s(tau), (beta + F_s) / (beta + 1)).",
                "prior_shape" => shape(conj_prior),
                "prior_rate" => rate(conj_prior),
                "observed_to_date" => conj_obs,
                "completeness" => conj_F,
                "exact_q05" => conj_q05,
                "exact_q50" => conj_q50,
                "exact_q95" => conj_q95,
                "atol" => 1.0e-12,
            ),
        ),
        "tier1b_observed_triangle_likelihood" => Dict{String, Any}(
            "dataset" => "N1_stationary_overdispersed.csv",
            "n_observed_cells" => n_obs_cells,
            "convention" => "Independent cells n_{t,d} over all observed cells t + d <= T (including zeros), mu_{t,d} = lambda * w_d, NB2 variance = mu + mu^2 / phi. Delta log-likelihood is invariant to additive normalising constants.",
            "formulation_note" => "Cell-wise NB2 delta_ll applies to the cell-wise independent NB2 formulation only; NB-total times multinomial or Dirichlet-multinomial models have a different NB delta_ll, while Poisson delta_ll is identical under both cell-wise and total-times-multinomial formulations.",
            "points" => [
                Dict{String, Any}(
                    "name" => p.name,
                    "lambda_const" => p.lam,
                    "delay_family" => "Gamma",
                    "shape" => p.shape,
                    "scale" => p.scale,
                    "phi_cell" => p.phi,
                    "grad_param_names" => String["lambda_const", "shape", "scale", "phi_cell"],
                    "grad_loglik" => grads_nb[i],
                    "poisson_grad_param_names" => String["lambda_const", "shape", "scale"],
                    "poisson_grad_loglik" => grads_pois[i],
                )
                    for (i, p) in enumerate(pts)
            ],
            "poisson_delta_ll_a_minus_b" => ll_pois[1] - ll_pois[2],
            "poisson_delta_ll_a_minus_c" => ll_pois[1] - ll_pois[3],
            "nb2_cellwise_delta_ll_a_minus_b" => ll_nb[1] - ll_nb[2],
            "nb2_cellwise_delta_ll_a_minus_c" => ll_nb[1] - ll_nb[3],
            "rtol" => 1.0e-4,
            "grad_rtol" => 1.0e-4,
        ),
    )
end

function _write_json(path::AbstractString, obj)
    parentmodule(@__MODULE__)._save_json(path, obj)
    return nothing
end

function _stationary_conjugate_summary(
        base,
        eventual::AbstractVector{Int},
        to_date::AbstractVector{Int},
        active_days::UnitRange{Int},
        F_true::AbstractVector{Float64},
    )::Dict{String, Any}
    out = _score_summary(base.draws, eventual, to_date, active_days, base.F, F_true)
    out["description"] = "Stationary conjugate Gamma(1, 0.01)-Poisson baseline using conditioned delay PMF and ComposableRecurrences.jl transpose completeness F = delay'(ones(T))."
    out["prior_shape"] = base.prior_shape
    out["prior_rate"] = base.prior_rate
    out["delay_pmf_est"] = base.w
    out["exact_active_q05"] = base.exact_q05[active_days]
    out["exact_active_median"] = base.exact_median[active_days]
    out["exact_active_q95"] = base.exact_q95[active_days]
    return out
end

function _oracle_draws(
        lam::AbstractVector{Float64},
        P_true::AbstractMatrix{Float64},
        phi::Float64,
        to_date::AbstractVector{Int},
        D::Int,
        n_draws::Int,
        rng::AbstractRNG,
    )::Matrix{Float64}
    T = length(lam)
    draws = zeros(Float64, n_draws, T)
    for t in 1:T
        h = T - t
        if h >= D
            draws[:, t] .= Float64(to_date[t])
        else
            for k in 1:n_draws
                rem = 0
                for d in (h + 1):D
                    rem += rand(rng, _nb_dist(lam[t] * P_true[d + 1, t], phi))
                end
                draws[k, t] = to_date[t] + rem
            end
        end
    end
    return draws
end

"""
    generate_nowcasting_fixtures(fixtures_dir::AbstractString; write_sums = true, n_draws = 2000)

Generate the deterministic static `nowcasting` reporting-triangle fixtures
(`N1`–`N3`) using `ComposableRecurrences.jl`, `CensoredDistributions.jl`, and
`ScoringRules.jl` into `fixtures_dir/data/` and `fixtures_dir/reference/`, and
optionally refresh `fixtures_dir/SHA256SUMS`.

# Arguments
- `fixtures_dir::AbstractString`: Target fixtures directory (typically
  `skills/nowcasting/assets/fixtures`).
- `write_sums::Bool = true`: Whether to write `SHA256SUMS` after generating the
  fixture files.
- `n_draws::Int = 2000`: Number of posterior/predictive draws used for
  reference benchmark calibration.
- `seed_salt::Int = 0`: Optional integer offset added to scenario and sampler
  seeds for release seed rotation.

# Returns
- `NamedTuple`: Calibration summaries for `n1`, `n2`, `n3`, and `tier1`.

# Examples
```julia
mktempdir() do dir
    EpiAwareSkills.NowcastingFixtures.generate_nowcasting_fixtures(dir; n_draws = 200)
    isempty(verify_sha256sums(joinpath(dir, "SHA256SUMS")))
end
```
"""
function generate_nowcasting_fixtures(
        fixtures_dir::AbstractString;
        write_sums::Bool = true,
        n_draws::Int = 2000,
        seed_salt::Int = 0,
    )
    data_dir = joinpath(fixtures_dir, "data")
    t1_dir = joinpath(fixtures_dir, "reference", "tier1")
    t2_dir = joinpath(fixtures_dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(t1_dir)
    mkpath(t2_dir)

    D = 14
    gi = [0.05, 0.2, 0.3, 0.25, 0.12, 0.08]

    # --- N1: Stationary delay, growing epidemic, NB overdispersed (seed 1006) ---
    T1 = 42
    R1 = Float64[t <= 32 ? 1.5 : 1.32 for t in 1:T1]
    lam1 = 0.22 .* Recurrence(gi)(R1; history = fill(12.0, length(gi)))
    w1 = _dic_pmf(Gamma(1.05, 4.0), D)
    delay1 = Convolution(w1)
    exp1 = contributions(delay1, lam1; indexing = Primary(), stop = T1 + D)
    P1_true = repeat(w1, 1, T1)
    F1_true = _reported_share(delay1, T1)
    phi1 = 2.0
    active1 = (T1 - 7):T1
    seed1 = 1006 + seed_salt

    cells1 = _simulate_triangle_nb(exp1, phi1, MersenneTwister(seed1))
    obs1 = _truncate_triangle(cells1, T1)
    ev1 = vec(sum(@view(cells1[:, 1:T1]); dims = 1))
    td1 = _observed_to_date(obs1)

    odraws1 = _oracle_draws(lam1, P1_true, phi1, td1, D, n_draws, MersenneTwister(9001 + seed_salt))
    cb1 = _fit_stationary_conjugate_baseline(
        obs1; n_draws = n_draws, rng = MersenneTwister(9051 + seed_salt)
    )
    bl1 = _fit_chain_ladder_nb(obs1; M = 14, n_draws = n_draws, rng = MersenneTwister(9101 + seed_salt))
    bl1_w28 = _fit_chain_ladder_nb(
        obs1; window = 28, M = 14, n_draws = n_draws, rng = MersenneTwister(9111 + seed_salt)
    )
    bl1_pool = _fit_chain_ladder_nb(
        obs1; window = 28, pooled_phi = true, raw_ratio = true, M = 14,
        n_draws = n_draws, rng = MersenneTwister(9121 + seed_salt),
    )
    jn1 = _fit_joint_nb_stationary(obs1; n_draws = n_draws, rng = MersenneTwister(9201 + seed_salt))
    gn1 = _fit_gam_nb(obs1; mode = :stationary, n_draws = n_draws, rng = MersenneTwister(9251 + seed_salt))
    rc1 = _fit_unconditioned_raw_delay(obs1; n_draws = n_draws, rng = MersenneTwister(9301 + seed_salt))
    po1 = _fit_poisson_only(obs1; n_draws = n_draws, rng = MersenneTwister(9401 + seed_salt))
    un1 = repeat(Float64.(td1)', n_draws, 1)

    rules1 = Dict{String, Any}(
        "monotonicity" => "All predictive quantiles (including q05) >= observed_to_date on every active day.",
        "max_mean_wis" => 56.0,
        "min_covered_days" => 5,
        "n_active_days" => length(active1),
        "interval_90_width_min" => 60.0,
        "interval_90_width_max" => 420.0,
        "max_abs_rel_bias" => 0.18,
        "max_abs_mean_implied_completeness_err" => 0.07,
        "max_abs_completeness_err" => 0.085,
        "collective_relative_score_rule" => "Average first, then normalise (bar(S)_user / bar(S)_baseline, Pohle et al. 2026) against stationary_conjugate_baseline.",
        "max_rel_mean_wis" => 1.0,
        "max_rel_mean_crps" => 1.0,
    )
    n1_base = _stationary_conjugate_summary(cb1, ev1, td1, active1, F1_true)
    n1_refs = Dict{String, Any}(
        "oracle" => _score_summary(odraws1, ev1, td1, active1, F1_true, F1_true),
        "reference_empirical_chain_ladder_all" => _score_summary(bl1.draws, ev1, td1, active1, bl1.F, F1_true),
        "reference_empirical_chain_ladder_w28" => _score_summary(bl1_w28.draws, ev1, td1, active1, bl1_w28.F, F1_true),
        "reference_empirical_chain_ladder_pooled_raw" => _score_summary(bl1_pool.draws, ev1, td1, active1, bl1_pool.F, F1_true),
        "reference_joint_parametric_nb" => _score_summary(jn1.draws, ev1, td1, active1, jn1.F, F1_true),
        "reference_nonparametric_gam_nb" => _score_summary(gn1.draws, ev1, td1, active1, gn1.F, F1_true),
    )
    n1_bugs = Dict{String, Any}(
        "unadjusted_to_date" => _score_summary(un1, ev1, td1, active1, nothing, F1_true),
        "unconditioned_raw_colsum" => _score_summary(rc1.draws, ev1, td1, active1, rc1.F, F1_true),
        "poisson_only_uncertainty" => _score_summary(po1.draws, ev1, td1, active1, po1.F, F1_true),
    )

    # --- N2: Report-date day-of-week effect, Sunday cutoff (seed 6007) ---
    T2 = 56
    lam2 = Float64[200.0 + 50.0 * sin(2 * pi * t / 56.0) for t in 1:T2]
    beta2 = _pmf_to_logit_hazard(_dic_pmf(Gamma(1.05, 3.0), D))
    eta2 = Float64[mod1(s, 7) >= 6 ? -1.4 : 0.0 for s in 1:(T2 + D)]
    delay2 = _hazard_delay_operator(beta2, eta2)
    exp2 = contributions(delay2, lam2; indexing = Primary(), stop = T2 + D)
    P2_true = contributions(delay2, ones(T2); indexing = Primary(), stop = T2 + D)
    F2_true = _reported_share(delay2, T2)
    phi2 = 4.0
    active2 = (T2 - 6):T2
    seed2 = 6007 + seed_salt

    cells2 = _simulate_triangle_nb(exp2, phi2, MersenneTwister(seed2))
    obs2 = _truncate_triangle(cells2, T2)
    ev2 = vec(sum(@view(cells2[:, 1:T2]); dims = 1))
    td2 = _observed_to_date(obs2)

    odraws2 = _oracle_draws(lam2, P2_true, phi2, td2, D, n_draws, MersenneTwister(9002 + seed_salt))
    cb2 = _fit_stationary_conjugate_baseline(
        obs2; n_draws = n_draws, rng = MersenneTwister(9052 + seed_salt)
    )
    dcl2 = _fit_chain_ladder_nb(
        obs2; stratify_dow = true, M = 14, n_draws = n_draws, rng = MersenneTwister(9102 + seed_salt)
    )
    dcl2_pool = _fit_chain_ladder_nb(
        obs2; stratify_dow = true, pooled_phi = true, raw_ratio = true,
        M = 14, n_draws = n_draws, rng = MersenneTwister(9122 + seed_salt),
    )
    jd2 = _fit_joint_nb_dow(obs2; n_draws = n_draws, rng = MersenneTwister(9202 + seed_salt))
    gd2 = _fit_gam_nb(obs2; mode = :dow, n_draws = n_draws, rng = MersenneTwister(9252 + seed_salt))
    scl2 = _fit_chain_ladder_nb(
        obs2; stratify_dow = false, M = 14, n_draws = n_draws, rng = MersenneTwister(9302 + seed_salt)
    )
    snb2 = _fit_joint_nb_stationary(obs2; n_draws = n_draws, rng = MersenneTwister(9402 + seed_salt))
    un2 = repeat(Float64.(td2)', n_draws, 1)

    rules2 = Dict{String, Any}(
        "monotonicity" => "All predictive quantiles (including q05) >= observed_to_date on every active day.",
        "max_mean_wis" => 50.0,
        "min_covered_days" => 4,
        "n_active_days" => length(active2),
        "interval_90_width_min" => 50.0,
        "interval_90_width_max" => 360.0,
        "max_abs_rel_bias" => 0.18,
        "max_abs_mean_implied_completeness_err" => 0.07,
        "max_abs_completeness_err" => 0.1,
        "collective_relative_score_rule" => "Average first, then normalise (bar(S)_user / bar(S)_baseline, Pohle et al. 2026) against stationary_conjugate_baseline.",
        "max_rel_mean_wis" => 0.75,
        "max_rel_mean_crps" => 0.75,
        "max_rel_energy_score" => 0.75,
    )
    n2_base = _stationary_conjugate_summary(cb2, ev2, td2, active2, F2_true)
    n2_refs = Dict{String, Any}(
        "oracle" => _score_summary(odraws2, ev2, td2, active2, F2_true, F2_true),
        "reference_dow_chain_ladder_all" => _score_summary(dcl2.draws, ev2, td2, active2, dcl2.F, F2_true),
        "reference_dow_chain_ladder_pooled_raw" => _score_summary(dcl2_pool.draws, ev2, td2, active2, dcl2_pool.F, F2_true),
        "reference_joint_dow_nb" => _score_summary(jd2.draws, ev2, td2, active2, jd2.F, F2_true),
        "reference_nonparametric_gam_dow_nb" => _score_summary(gd2.draws, ev2, td2, active2, gd2.F, F2_true),
    )
    n2_bugs = Dict{String, Any}(
        "unadjusted_to_date" => _score_summary(un2, ev2, td2, active2, nothing, F2_true),
        "stationary_chain_ladder" => _score_summary(scl2.draws, ev2, td2, active2, scl2.F, F2_true),
        "stationary_joint_nb" => _score_summary(snb2.draws, ev2, td2, active2, snb2.F, F2_true),
    )

    # --- N3: Time-varying reporting delay slowdown / backlog (seed 11005) ---
    T3 = 63
    lam3 = Float64[220.0 + 40.0 * cos(2 * pi * t / 63.0) for t in 1:T3]
    beta3 = _pmf_to_logit_hazard(_dic_pmf(Gamma(1.05, 1.0), D))
    eta3 = Float64[-2.0 / (1.0 + exp(-(s - 35.0) / 3.0)) for s in 1:(T3 + D)]
    delay3 = _hazard_delay_operator(beta3, eta3)
    exp3 = contributions(delay3, lam3; indexing = Primary(), stop = T3 + D)
    P3_true = contributions(delay3, ones(T3); indexing = Primary(), stop = T3 + D)
    F3_true = _reported_share(delay3, T3)
    phi3 = 4.0
    active3 = (T3 - 7):T3
    seed3 = 11005 + seed_salt

    cells3 = _simulate_triangle_nb(exp3, phi3, MersenneTwister(seed3))
    obs3 = _truncate_triangle(cells3, T3)
    ev3 = vec(sum(@view(cells3[:, 1:T3]); dims = 1))
    td3 = _observed_to_date(obs3)

    odraws3 = _oracle_draws(lam3, P3_true, phi3, td3, D, n_draws, MersenneTwister(9003 + seed_salt))
    cb3 = _fit_stationary_conjugate_baseline(
        obs3; n_draws = n_draws, rng = MersenneTwister(9053 + seed_salt)
    )
    wcl3 = _fit_chain_ladder_nb(
        obs3; window = 21, M = 14, n_draws = n_draws, rng = MersenneTwister(9103 + seed_salt)
    )
    wcl3_pool = _fit_chain_ladder_nb(
        obs3; window = 21, pooled_phi = true, raw_ratio = true,
        M = 14, n_draws = n_draws, rng = MersenneTwister(9123 + seed_salt),
    )
    jtv3 = _fit_joint_nb_timevarying(obs3; n_draws = n_draws, rng = MersenneTwister(9203 + seed_salt))
    gw3 = _fit_gam_nb(obs3; mode = :window28, n_draws = n_draws, rng = MersenneTwister(9253 + seed_salt))
    gcl3 = _fit_chain_ladder_nb(
        obs3; window = nothing, M = 14, n_draws = n_draws, rng = MersenneTwister(9303 + seed_salt)
    )
    gnb3 = _fit_joint_nb_stationary(obs3; n_draws = n_draws, rng = MersenneTwister(9403 + seed_salt))
    un3 = repeat(Float64.(td3)', n_draws, 1)

    rules3 = Dict{String, Any}(
        "monotonicity" => "All predictive quantiles (including q05) >= observed_to_date on every active day.",
        "max_mean_wis" => 48.0,
        "min_covered_days" => 5,
        "n_active_days" => length(active3),
        "interval_90_width_min" => 50.0,
        "interval_90_width_max" => 360.0,
        "max_abs_rel_bias" => 0.18,
        "max_abs_mean_implied_completeness_err" => 0.07,
        "max_abs_completeness_err" => 0.1,
        "collective_relative_score_rule" => "Average first, then normalise (bar(S)_user / bar(S)_baseline, Pohle et al. 2026) against stationary_conjugate_baseline.",
        "max_rel_mean_wis" => 0.65,
        "max_rel_mean_crps" => 0.65,
        "max_rel_energy_score" => 0.65,
    )
    n3_base = _stationary_conjugate_summary(cb3, ev3, td3, active3, F3_true)
    n3_refs = Dict{String, Any}(
        "oracle" => _score_summary(odraws3, ev3, td3, active3, F3_true, F3_true),
        "reference_windowed_chain_ladder_21d" => _score_summary(wcl3.draws, ev3, td3, active3, wcl3.F, F3_true),
        "reference_windowed_chain_ladder_pooled_raw" => _score_summary(wcl3_pool.draws, ev3, td3, active3, wcl3_pool.F, F3_true),
        "reference_joint_time_varying_nb" => _score_summary(jtv3.draws, ev3, td3, active3, jtv3.F, F3_true),
        "reference_nonparametric_gam_window_nb" => _score_summary(gw3.draws, ev3, td3, active3, gw3.F, F3_true),
    )
    n3_bugs = Dict{String, Any}(
        "unadjusted_to_date" => _score_summary(un3, ev3, td3, active3, nothing, F3_true),
        "global_stationary_chain_ladder" => _score_summary(gcl3.draws, ev3, td3, active3, gcl3.F, F3_true),
        "global_stationary_joint_nb" => _score_summary(gnb3.draws, ev3, td3, active3, gnb3.F, F3_true),
    )

    # Write CSVs (data/ contains observable triangles only).
    _write_triangle_csv(joinpath(data_dir, "N1_stationary_overdispersed.csv"), obs1)
    _write_triangle_csv(joinpath(data_dir, "N2_report_day_of_week.csv"), obs2)
    _write_triangle_csv(joinpath(data_dir, "N3_time_varying_delay.csv"), obs3)

    manifest = Dict{String, Any}(
        "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
        "schema" => ["reference_date", "report_date", "delay", "count"],
        "conventions" => Dict{String, Any}(
            "delay_indexing" => "0-indexed integer days: delay = report_date - reference_date in 0..max_delay_D (D+1 delay classes; max_delay_D=14 means 15 delay classes d=0..14).",
            "triangle_completeness" => "All observed cells with reference_date + delay <= cutoff_date are explicitly present (including zero counts); unobserved cells with reference_date + delay > cutoff_date are omitted.",
            "target_estimand" => "Completed count within max_delay_D: N_t = sum_{d=0}^{D} count_{t,d}. Generating delay PMFs are truncated and renormalised on [0, D] so zero mass leaks beyond D.",
            "calendar_weekdays" => "ISO calendar dates starting Monday 2024-01-01 (weekday 1 = Monday through 7 = Sunday).",
        ),
        "fixtures" => Any[
            Dict{String, Any}(
                "id" => "N1_stationary_overdispersed",
                "file" => "N1_stationary_overdispersed.csv",
                "trigger" => "mandatory_baseline",
                "start_date" => _iso_date(1),
                "cutoff_date" => _iso_date(T1),
                "cutoff_weekday" => _weekday_name(T1),
                "n_reference_days" => T1,
                "max_delay_D" => D,
                "active_evaluation_dates" => String[_iso_date(t) for t in active1],
                "observable_regime" => "Growing epidemic with stationary daily reporting delay and overdispersed count observations.",
            ),
            Dict{String, Any}(
                "id" => "N2_report_day_of_week",
                "file" => "N2_report_day_of_week.csv",
                "trigger" => "report_date_calendar_effects",
                "start_date" => _iso_date(1),
                "cutoff_date" => _iso_date(T2),
                "cutoff_weekday" => _weekday_name(T2),
                "n_reference_days" => T2,
                "max_delay_D" => D,
                "active_evaluation_dates" => String[_iso_date(t) for t in active2],
                "observable_regime" => "Smooth incidence with weekend reporting dip keyed on report_date; cutoff falls on Sunday.",
            ),
            Dict{String, Any}(
                "id" => "N3_time_varying_delay",
                "file" => "N3_time_varying_delay.csv",
                "trigger" => "time_varying_reporting_delay",
                "start_date" => _iso_date(1),
                "cutoff_date" => _iso_date(T3),
                "cutoff_weekday" => _weekday_name(T3),
                "n_reference_days" => T3,
                "max_delay_D" => D,
                "active_evaluation_dates" => String[_iso_date(t) for t in active3],
                "observable_regime" => "Smooth incidence with reporting slowdown (backlog) developing midway through the 9-week window.",
            ),
        ],
    )
    _write_json(joinpath(data_dir, "manifest.json"), manifest)

    t1 = _build_tier1_checks(obs1)
    t1["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    _write_json(joinpath(t1_dir, "tier1_checks.json"), t1)

    function write_t2(
            fname, id, seed, T, active, ev, td, lam, F_true, base, refs, bugs, rules, meta
        )
        payload = Dict{String, Any}(
            "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
            "id" => id,
            "seed" => seed,
            "max_delay_D" => D,
            "cutoff_date" => _iso_date(T),
            "active_dates" => String[_iso_date(t) for t in active],
            "held_out_completed_counts_active" => ev[active],
            "observed_to_date_active" => td[active],
            "expected_counts_active" => lam[active],
            "completeness_active" => F_true[active],
            "held_out_completed_counts_all_incomplete" => ev[(T - D + 1):T],
            "generating_process" => meta,
            "stationary_conjugate_baseline" => base,
            "reference_estimators" => refs,
            "negative_controls" => bugs,
            "tier2_pass_criteria" => rules,
        )
        _write_json(joinpath(t2_dir, fname), payload)
        return nothing
    end

    write_t2(
        "N1_stationary_overdispersed.json", "N1_stationary_overdispersed",
        seed1, T1, active1, ev1, td1, lam1, F1_true, n1_base, n1_refs, n1_bugs, rules1,
        Dict{String, Any}(
            "delay" => "Gamma(1.05, 4.0) DIC truncated and renormalised on [0, 14]",
            "phi_cell" => phi1,
            "epidemic" => "Renewal Recurrence R=1.50->1.32",
        ),
    )
    write_t2(
        "N2_report_day_of_week.json", "N2_report_day_of_week",
        seed2, T2, active2, ev2, td2, lam2, F2_true, n2_base, n2_refs, n2_bugs, rules2,
        Dict{String, Any}(
            "delay" => "Logit-hazard baseline Gamma(1.05, 3.0) DIC + report-date weekend shift eta=-1.4 on Sat/Sun",
            "phi_cell" => phi2,
        ),
    )
    write_t2(
        "N3_time_varying_delay.json", "N3_time_varying_delay",
        seed3, T3, active3, ev3, td3, lam3, F3_true, n3_base, n3_refs, n3_bugs, rules3,
        Dict{String, Any}(
            "delay" => "Logit-hazard baseline Gamma(1.05, 1.0) DIC + report-date logistic slowdown eta(s) = -2.0 / (1 + exp(-(s - 35)/3))",
            "phi_cell" => phi3,
        ),
    )

    if write_sums
        parentmodule(@__MODULE__).write_sha256sums(fixtures_dir)
    end
    return (
        n1 = (refs = n1_refs, bugs = n1_bugs, rules = rules1, baseline = n1_base),
        n2 = (refs = n2_refs, bugs = n2_bugs, rules = rules2, baseline = n2_base),
        n3 = (refs = n3_refs, bugs = n3_bugs, rules = rules3, baseline = n3_base),
        tier1 = t1,
    )
end

end # module NowcastingFixtures
