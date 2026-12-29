# Deterministic generator for `skills/growth-rate-estimation/assets/fixtures/`.
# Produces three compact static CSV fixtures (`G1`–`G3` plus `G3_gi_pmf.csv`),
# observable `manifest.json`, off-truth Tier 1 checks, held-out Tier 2
# benchmarks (both NB2 smoother and renewal-derived) and negative controls,
# and a `SHA256SUMS` checksum manifest.

@doc raw"""
    GrowthRateEstimationFixtures

Internal deterministic generator for the `growth-rate-estimation` skill
canonical fixtures (`G1`–`G3`) under
`skills/growth-rate-estimation/assets/fixtures/`, built on
`ComposableRecurrences.jl` and `CensoredDistributions.jl`.
"""
module GrowthRateEstimationFixtures

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION, write_sha256sums
using ..FixtureUtils:
    censored_pmf, mle_cov, nb2, optimize_checked, renewal_forward, save_json,
    write_csv
using ADTypes: AutoForwardDiff
using ComposableRecurrences: Convolution, Recurrence, growth_gain
using Dates: Date, Day
using Distributions: Gamma, Poisson, logpdf
using ForwardDiff: ForwardDiff
using LinearAlgebra: Symmetric, diag, dot, logdet
using Optim: LBFGS, Newton, Optim
using Printf: @sprintf
using Random: AbstractRNG, MersenneTwister
using Statistics: mean, std

const _COMMITTED_SEED = 2026052
const _VALID_OBS_MODELS = (:nb, :poisson)

function _renewal_growth_rates(
        theta::AbstractVector{<:Real},
        gi::AbstractVector{<:Real},
        w::AbstractVector{<:Real},
        completeness::AbstractVector{<:Real},
    )
    T = length(theta) - 1
    R = exp.(clamp.(theta[1:T], -3.0, 3.0))
    I0 = exp(clamp(theta[T + 1], -5.0, 14.0))
    fwd = renewal_forward(R, I0, gi, w; completeness = completeness)
    return [log(fwd.I_t[t] / fwd.I_t[t - 1]) for t in 2:T]
end

function _rw1_renewal_precision(T::Int, sigma_R::Float64)::Matrix{Float64}
    P = zeros(Float64, T + 1, T + 1)
    inv_var = 1.0 / (sigma_R^2)
    for t in 2:T
        P[t, t] += inv_var
        P[t - 1, t - 1] += inv_var
        P[t, t - 1] -= inv_var
        P[t - 1, t] -= inv_var
    end
    P[1, 1] += 1.0 / (0.6^2)
    P[T + 1, T + 1] += 1.0 / (2.0^2)
    return P
end

# The Laplace approximation and its random walk priors stay by hand. They are
# the reference that a user's own fit is compared with, so they use Optim only
# and no modelling package.
function _laplace(
        nlp,
        theta0::AbstractVector{<:Real},
        ldet_p::Real;
        method,
        iterations::Int,
        g_tol::Float64,
    )
    res = optimize_checked(
        nlp,
        copy(theta0),
        method,
        Optim.Options(; iterations = iterations, g_tol = g_tol);
        autodiff = AutoForwardDiff(),
    )
    theta = Optim.minimizer(res)
    cov = mle_cov(nlp, theta)
    ldet_h = -logdet(Symmetric(cov))
    lml = -Optim.minimum(res) + 0.5 * ldet_p - 0.5 * ldet_h
    return (; theta, cov, lml)
end

function _fit_renewal_nb(
        y::AbstractVector{<:Integer},
        gi::AbstractVector{<:Real},
        w::AbstractVector{<:Real},
        completeness::AbstractVector{<:Real},
    )
    T = length(y)
    log_I0_prior = log(
        max(
            mean(
                Float64.(y[1:min(7, T)]) ./ max.(completeness[1:min(7, T)], 0.1)
            ),
            5.0
        )
    )
    sigma_grid = (0.04, 0.08, 0.14)
    phi_grid = (4.0, 6.0, 8.0, 12.0, 20.0)
    mu_prior = zeros(Float64, T + 1)
    mu_prior[T + 1] = log_I0_prior

    best_lml = -Inf
    best_r_hat = zeros(Float64, T - 1)
    best_r_sd = zeros(Float64, T - 1)
    best_R_hat = ones(Float64, T)
    best_sigma = 0.08
    best_phi = 8.0

    for sigma_R in sigma_grid
        P = _rw1_renewal_precision(T, sigma_R)
        ldet_p = logdet(Symmetric(P))

        for phi in phi_grid
            function neg_log_post(theta::AbstractVector{S}) where {S <: Real}
                R = exp.(clamp.(theta[1:T], -3.0, 3.0))
                I0 = exp(clamp(theta[T + 1], -5.0, 14.0))
                fwd = renewal_forward(R, I0, gi, w; completeness = completeness)
                ll = sum(logpdf(nb2(fwd.mu_t[t], phi), y[t]) for t in 1:T)
                diff = theta .- mu_prior
                return -(ll - S(0.5) * dot(diff, P * diff))
            end

            lap = _laplace(
                neg_log_post,
                mu_prior,
                ldet_p;
                method = LBFGS(),
                iterations = 1000,
                g_tol = 1.0e-8,
            )

            if lap.lml > best_lml
                best_lml = lap.lml
                J_r = ForwardDiff.jacobian(
                    th -> _renewal_growth_rates(
                        th,
                        gi,
                        w,
                        completeness
                    ), lap.theta
                )
                cov_r = J_r * lap.cov * J_r'
                best_r_hat = _renewal_growth_rates(
                    lap.theta,
                    gi,
                    w,
                    completeness
                )
                best_r_sd = sqrt.(max.(diag(cov_r), 1.0e-12))
                best_R_hat = exp.(clamp.(lap.theta[1:T], -3.0, 3.0))
                best_sigma = sigma_R
                best_phi = phi
            end
        end
    end

    return (;
        r_hat = best_r_hat,
        r_sd = best_r_sd,
        R_hat = best_R_hat,
        sigma_R = best_sigma,
        phi = best_phi,
    )
end

function _rw2_precision(T::Int, sigma_r::Float64)::Matrix{Float64}
    P = zeros(Float64, T, T)
    inv_var = 1.0 / (sigma_r^2)
    for t in 3:T
        P[t, t] += inv_var
        P[t - 1, t - 1] += 4.0 * inv_var
        P[t - 2, t - 2] += inv_var
        P[t, t - 1] -= 2.0 * inv_var
        P[t - 1, t] -= 2.0 * inv_var
        P[t, t - 2] += inv_var
        P[t - 2, t] += inv_var
        P[t - 1, t - 2] -= 2.0 * inv_var
        P[t - 2, t - 1] -= 2.0 * inv_var
    end
    # Weak ridge on initial level and initial slope.
    P[1, 1] += 1.0e-2
    P[2, 2] += 1.0e-2
    return P
end

function _fit_rw2_smoother(
        y::AbstractVector{<:Integer},
        completeness::AbstractVector{<:Real};
        obs_model::Symbol = :nb,
    )
    obs_model in _VALID_OBS_MODELS || throw(
        ArgumentError(
            "Unsupported obs_model=$(repr(obs_model)); expected one of " *
                "$_VALID_OBS_MODELS",
        ),
    )
    T = length(y)
    sigma_grid = (0.008, 0.015, 0.025, 0.04, 0.065)
    phi_grid = obs_model == :nb ? (4.0, 6.0, 8.0, 12.0, 20.0) : (Inf,)
    eta0 = Float64[
        log(max((y[t] + 0.5) / max(completeness[t], 0.05), 1.0)) for t in 1:T
    ]

    best_lml = -Inf
    best_eta = zeros(Float64, T)
    best_cov = zeros(Float64, T, T)
    best_sigma = 0.02
    best_phi = obs_model == :nb ? 8.0 : Inf

    for sigma_r in sigma_grid
        P = _rw2_precision(T, sigma_r)
        ldet_p = logdet(Symmetric(P))

        for phi in phi_grid
            function neg_log_post(eta::AbstractVector{S}) where {S <: Real}
                ll = zero(S)
                for t in 1:T
                    mu = max(
                        completeness[t] * exp(clamp(eta[t], -10.0, 14.0)),
                        S(1.0e-10)
                    )
                    ll += obs_model == :nb ?
                        logpdf(nb2(mu, phi), y[t]) :
                        logpdf(Poisson(mu), y[t])
                end
                return -(ll - S(0.5) * dot(eta, P * eta))
            end

            lap = _laplace(
                neg_log_post,
                eta0,
                ldet_p;
                method = Newton(),
                iterations = 100,
                g_tol = 1.0e-9,
            )

            if lap.lml > best_lml
                best_lml = lap.lml
                best_eta = copy(lap.theta)
                best_cov = lap.cov
                best_sigma = sigma_r
                best_phi = phi
            end
        end
    end

    r_hat = Float64[best_eta[t] - best_eta[t - 1] for t in 2:T]
    r_sd = Float64[
        sqrt(
            max(
                best_cov[t, t] + best_cov[t - 1, t - 1] -
                    2.0 * best_cov[t, t - 1],
                1.0e-12
            )
        )
            for t in 2:T
    ]
    return (;
        eta = best_eta,
        r_hat = r_hat,
        r_sd = r_sd,
        sigma_r = best_sigma,
        phi = best_phi,
    )
end

function _build_g1(
        rng::AbstractRNG,
        gi::AbstractVector{<:Real},
        w_obs::AbstractVector{<:Real},
    )
    T = 70
    phi_true = 8.0
    ones_comp = ones(Float64, T)
    # Smoothly varying latent R_t generating positive growth -> peak -> decline.
    R_true = Float64[1.1 + 0.55 * cos(pi * (t - 1) / 55.0) for t in 1:T]
    fwd = renewal_forward(R_true, 45.0, gi, w_obs; completeness = ones_comp)
    r_true = Float64[
        log(fwd.I_t[t] / fwd.I_t[t - 1]) for t in 2:length(fwd.I_t)
    ]
    y = Int[rand(rng, nb2(fwd.mu_t[t], phi_true)) for t in 1:T]

    fit_nb = _fit_rw2_smoother(y, ones_comp; obs_model = :nb)
    fit_ren = _fit_renewal_nb(y, gi, w_obs, ones_comp)
    fit_pois = _fit_rw2_smoother(y, ones_comp; obs_model = :poisson)
    r_raw = Float64[log((y[t] + 0.5) / (y[t - 1] + 0.5)) for t in 2:T]

    rmse(est) = sqrt(mean((est .- r_true) .^ 2))
    cov95(est, sd) = mean(
        abs(est[i] - r_true[i]) <= 1.96 * sd[i] for i in eachindex(r_true)
    )

    header = "day,date,cases"
    rows = String[
        @sprintf(
            "%d,%s,%d",
            t,
            string(Date(2024, 1, 1) + Day(t - 1)),
            y[t]
        ) for t in 1:T
    ]

    tier2 = Dict{String, Any}(
        "fixture_id" => "G1_overdispersed_changing_growth",
        "truth" => Dict{String, Any}(
            "phi_true" => phi_true,
            "R_true" => round.(R_true; digits = 4),
            "I_true" => round.(fwd.I_t; digits = 4),
            "r_true" => round.(r_true; digits = 4),
            "r_initial_day2" => round(r_true[1]; digits = 4),
            "r_final_day70" => round(r_true[end]; digits = 4),
        ),
        "reference_estimators" => Dict{String, Any}(
            "nb2_rw2_laplace_smoother" => Dict{String, Any}(
                "method" => "nb2_rw2_laplace_smoother",
                "r_rmse" => round(rmse(fit_nb.r_hat); digits = 4),
                "r_coverage_95" => round(
                    cov95(fit_nb.r_hat, fit_nb.r_sd);
                    digits = 4
                ),
                "sigma_r_hat" => fit_nb.sigma_r,
                "phi_hat" => fit_nb.phi,
            ),
            "renewal_derived_nb2" => Dict{String, Any}(
                "method" => "renewal_derived_nb2",
                "r_rmse" => round(rmse(fit_ren.r_hat); digits = 4),
                "r_coverage_95" => round(
                    cov95(fit_ren.r_hat, fit_ren.r_sd);
                    digits = 4
                ),
                "sigma_R_hat" => fit_ren.sigma_R,
                "phi_hat" => fit_ren.phi,
            ),
        ),
        "negative_controls" => Dict{String, Any}(
            "raw_log_ratio" => Dict{String, Any}(
                "r_rmse" => round(rmse(r_raw); digits = 4),
                "r_sd" => round(std(r_raw); digits = 4),
            ),
            "poisson_smoother" => Dict{String, Any}(
                "r_rmse" => round(rmse(fit_pois.r_hat); digits = 4),
                "r_coverage_95" => round(
                    cov95(fit_pois.r_hat, fit_pois.r_sd);
                    digits = 4
                ),
            ),
        ),
        "acceptance_bands" => Dict{String, Any}(
            "max_r_rmse" => 0.04,
            "min_r_coverage_95" => 0.8,
        ),
    )
    return (; header, rows, tier2)
end

function _build_g2(
        rng::AbstractRNG,
        gi::AbstractVector{<:Real},
        w_obs::AbstractVector{<:Real},
        w_rep::AbstractVector{<:Real},
    )
    T = 56
    phi_true = 10.0
    R_const = 1.48
    R_true = fill(R_const, T)
    # Transpose of reporting-delay Convolution gives exact completeness share
    # F_t.
    F_comp = Float64.(Convolution(w_rep)'(ones(T)))
    fwd = renewal_forward(R_true, 35.0, gi, w_obs; completeness = F_comp)
    r_const = Float64(fwd.r0)

    y_obs = Int[rand(rng, nb2(fwd.mu_t[t], phi_true)) for t in 1:T]

    fit_adj = _fit_rw2_smoother(y_obs, F_comp; obs_model = :nb)
    fit_ren = _fit_renewal_nb(y_obs, gi, w_obs, F_comp)
    fit_unadj = _fit_rw2_smoother(y_obs, ones(Float64, T); obs_model = :nb)

    # Naive OLS log-linear regression over final 14 days (ignoring right
    # truncation).
    idx_14 = (T - 13):T
    x_14 = Float64.(1:14) .- mean(1:14)
    y_log14 = Float64[log(y_obs[t] + 0.5) for t in idx_14]
    naive_slope = dot(x_14, y_log14 .- mean(y_log14)) / dot(x_14, x_14)

    recent_idx = (T - 10):(T - 1) # last 10 transitions in r_hat (length T - 1)
    header = "day,date,observed_cases,completeness_F"
    rows = String[
        @sprintf(
            "%d,%s,%d,%.6f",
            t,
            string(Date(2024, 1, 1) + Day(t - 1)),
            y_obs[t],
            F_comp[t],
        ) for t in 1:T
    ]

    tier2 = Dict{String, Any}(
        "fixture_id" => "G2_realtime_truncated_growth",
        "truth" => Dict{String, Any}(
            "R_true" => R_const,
            "r_true" => round(r_const; digits = 4),
            "recent_10d_mean_r" => round(r_const; digits = 4),
            "phi_true" => phi_true,
        ),
        "reference_estimators" => Dict{String, Any}(
            "completeness_adjusted_nb2_rw2_smoother" => Dict{String, Any}(
                "method" => "completeness_adjusted_nb2_rw2_smoother",
                "recent_10d_mean_r" => round(
                    mean(fit_adj.r_hat[recent_idx]);
                    digits = 4
                ),
                "full_series_mean_r" => round(mean(fit_adj.r_hat); digits = 4),
            ),
            "completeness_adjusted_renewal_nb2" => Dict{String, Any}(
                "method" => "completeness_adjusted_renewal_nb2",
                "recent_10d_mean_r" => round(
                    mean(fit_ren.r_hat[recent_idx]);
                    digits = 4
                ),
                "full_series_mean_r" => round(mean(fit_ren.r_hat); digits = 4),
                "sigma_R_hat" => fit_ren.sigma_R,
                "phi_hat" => fit_ren.phi,
            ),
        ),
        "negative_controls" => Dict{String, Any}(
            "naive_log_linear_14d" => Dict{String, Any}(
                "slope_r" => round(naive_slope; digits = 4),
            ),
            "unadjusted_nb_smoother" => Dict{String, Any}(
                "recent_10d_mean_r" => round(
                    mean(fit_unadj.r_hat[recent_idx]);
                    digits = 4
                ),
            ),
        ),
        "acceptance_bands" => Dict{String, Any}(
            "recent_10d_mean_r_min" => 0.04,
            "recent_10d_mean_r_max" => 0.12,
        ),
    )
    return (; header, rows, tier2)
end

function _build_g3()
    # Empirical non-Gamma discrete 1-indexed generation interval (lags 1..14,
    # mean 7.22d, sd 2.31d) versus a matched-mean (~7.22d), wider-variance
    # serial interval (sd ~4.0d) demonstrating shape, SI-variance, and lag-0
    # bias.
    lags = collect(1:14)
    gi_raw = Float64[
        0.01, 0.02, 0.05, 0.07, 0.08, 0.1, 0.15,
        0.2, 0.17, 0.1, 0.04, 0.01, 0.0, 0.0,
    ]
    gi_pmf = gi_raw ./ sum(gi_raw)

    si_raw = Float64[
        0.085, 0.08, 0.075, 0.075, 0.07, 0.07, 0.07,
        0.07, 0.07, 0.07, 0.07, 0.068, 0.065, 0.062,
    ]
    si_pmf = si_raw ./ sum(si_raw)

    # Continuous Gamma matching exact discrete mean and variance of gi_pmf.
    mean_gi = sum(l * g for (l, g) in zip(lags, gi_pmf))
    var_gi = sum(((l - mean_gi)^2) * g for (l, g) in zip(lags, gi_pmf))
    theta_cont = var_gi / mean_gi
    alpha_cont = mean_gi / theta_cont

    rec_gi = Recurrence(gi_pmf)
    rec_si = Recurrence(si_pmf)

    scenarios = (
        ("S1_decline", -0.1, 0.015),
        ("S2_mild_decline", -0.05, 0.012),
        ("S3_flat_zero", 0.0, 0.01),
        ("S4_slow_growth", 0.04, 0.01),
        ("S5_moderate_growth", 0.08, 0.012),
        ("S6_fast_growth", 0.12, 0.015),
        ("S7_rapid_growth", 0.16, 0.018),
        ("S8_surge", 0.2, 0.02),
    )

    conv_rows = String[]
    conversions = Any[]
    for (sid, r_est, r_se) in scenarios
        push!(conv_rows, @sprintf("%s,%.4f,%.4f", sid, r_est, r_se))
        r_disc = growth_gain(rec_gi, r_est)
        r_lo = growth_gain(rec_gi, r_est - 1.96 * r_se)
        r_hi = growth_gain(rec_gi, r_est + 1.96 * r_se)
        r_si = growth_gain(rec_si, r_est)
        # Lag-0 shift negative control: multiplying lags by exp(+r) shifts l ->
        # l - 1.
        r_lag0 = exp(-r_est) * r_disc
        # Continuous Gamma MGF: (1 + r * theta_cont)^alpha_cont (valid for 1 +
        # r*theta > 0).
        r_cont = (1.0 + r_est * theta_cont)^alpha_cont
        push!(
            conversions,
            Dict{String, Any}(
                "scenario_id" => sid,
                "r_est" => r_est,
                "r_se" => r_se,
                "R_discrete_gi" => round(r_disc; digits = 6),
                "R_discrete_ci95_lo" => round(r_lo; digits = 6),
                "R_discrete_ci95_hi" => round(r_hi; digits = 6),
                "R_continuous_gamma" => round(r_cont; digits = 6),
                "R_si_substitution" => round(r_si; digits = 6),
                "R_lag0_shifted" => round(r_lag0; digits = 6),
            ),
        )
    end

    pmf_header = "lag,gi_pmf,si_pmf"
    pmf_rows = String[
        @sprintf(
            "%d,%.8f,%.8f",
            l,
            gi_pmf[i],
            si_pmf[i]
        ) for (i, l) in enumerate(lags)
    ]

    tier2 = Dict{String, Any}(
        "fixture_id" => "G3_wallinga_lipsitch_conversion",
        "gi_summary" => Dict{String, Any}(
            "mean_days" => round(mean_gi; digits = 4),
            "sd_days" => round(sqrt(var_gi); digits = 4),
            "si_mean_days" => round(
                sum(l * g for (l, g) in zip(lags, si_pmf));
                digits = 4
            ),
        ),
        "conversions" => conversions,
    )
    return (;
        conv_header = "scenario_id,r_est,r_se",
        conv_rows = conv_rows,
        pmf_header = pmf_header,
        pmf_rows = pmf_rows,
        tier2 = tier2,
    )
end

function _build_tier1()::Dict{String, Any}
    toy_pmf = [0.1, 0.4, 0.35, 0.15]
    toy_rec = Recurrence(toy_pmf)
    toy_w = [0.5, 0.35, 0.15]
    toy_R = [1.3, 1.3, 1.3, 0.9, 0.9, 0.9]
    toy_F = Float64.(Convolution(toy_w)'(ones(length(toy_R))))
    toy_fwd = renewal_forward(toy_R, 20.0, toy_pmf, toy_w; completeness = toy_F)
    toy_r_t = Float64[
        log(toy_fwd.I_t[t] / toy_fwd.I_t[t - 1]) for t in 2:length(toy_fwd.I_t)
    ]
    toy_ren_y = [21, 24, 26, 23, 19, 11]
    toy_ren_phi = 6.0
    T_toy = length(toy_R)
    function _toy_renewal_ll(theta::AbstractVector)
        fwd = renewal_forward(
            @view(theta[1:T_toy]),
            theta[T_toy + 1],
            toy_pmf,
            toy_w;
            completeness = toy_F,
        )
        phi = theta[T_toy + 2]
        return sum(logpdf(nb2(fwd.mu_t[i], phi), toy_ren_y[i]) for i in 1:T_toy)
    end
    toy_ren_theta0 = vcat(toy_R, [20.0, toy_ren_phi])
    toy_ren_ll = Float64(_toy_renewal_ll(toy_ren_theta0))
    toy_ren_grad = Float64.(
        ForwardDiff.gradient(_toy_renewal_ll, toy_ren_theta0)
    )
    toy_grad_names = vcat(["R_t[$t]" for t in 1:T_toy], ["I0", "phi"])

    toy_y = [18, 25, 34, 42]
    toy_mu_a = [20.0, 24.0, 30.0, 38.0]
    toy_mu_b = [20.0, 26.0, 33.0, 43.0]
    delta_ll = sum(
        logpdf(nb2(toy_mu_b[i], 6.0), toy_y[i]) for i in eachindex(toy_y)
    ) -
        sum(logpdf(nb2(toy_mu_a[i], 6.0), toy_y[i]) for i in eachindex(toy_y))
    return Dict{String, Any}(
        "purpose" => "Off-truth deterministic MGF, renewal growth, " *
            "doubling-time, and NB2 checks for Stage 3 Tier 1",
        "discrete_wallinga_lipsitch_toy" => Dict{String, Any}(
            "lag1_pmf" => toy_pmf,
            "R_at_r_zero" => round(growth_gain(toy_rec, 0.0); digits = 6),
            "R_at_r_pos_010" => round(growth_gain(toy_rec, 0.1); digits = 6),
            "R_at_r_neg_005" => round(growth_gain(toy_rec, -0.05); digits = 6),
        ),
        "renewal_growth_operator_toy" => Dict{String, Any}(
            "lag1_gi_pmf" => toy_pmf,
            "lag0_obs_delay_pmf" => toy_w,
            "R_t" => toy_R,
            "I0" => 20.0,
            "completeness_F" => round.(toy_F; digits = 6),
            "latent_I_t" => round.(toy_fwd.I_t; digits = 6),
            "expected_mu_t" => round.(toy_fwd.mu_t; digits = 6),
            "exact_r_t" => round.(toy_r_t; digits = 6),
            "toy_y" => toy_ren_y,
            "toy_phi" => toy_ren_phi,
            "toy_loglik" => round(toy_ren_ll; digits = 6),
            "grad_param_names" => toy_grad_names,
            "grad_loglik" => round.(toy_ren_grad; digits = 6),
            "grad_rtol" => 1.0e-4,
        ),
        "doubling_time_toy" => Dict{String, Any}(
            "r" => 0.1,
            "doubling_days_at_r_010" => round(log(2.0) / 0.1; digits = 6),
        ),
        "nb2_likelihood_delta_toy" => Dict{String, Any}(
            "y" => toy_y,
            "phi" => 6.0,
            "delta_loglik_b_minus_a" => round(delta_ll; digits = 6),
        ),
    )
end

@doc raw"""
    generate(dir::AbstractString; seed_salt::Integer = 0) -> Vector{String}

Generate the deterministic growth-rate and Wallinga–Lipsitch verification
fixtures (`G1`–`G3`) using `ComposableRecurrences.jl` and
`CensoredDistributions.jl`, observable `manifest.json`, off-truth Tier 1 checks,
held-out Tier 2 benchmarks (NB2 smoother and renewal-derived) and negative
controls, and `SHA256SUMS` checksum manifest under `dir`.

# Arguments
- `dir::AbstractString`: Output fixture directory (typically
  `skills/growth-rate-estimation/assets/fixtures/`).
- `seed_salt::Integer = 0`: Optional integer offset added to the scenario seed
  for release seed rotation.

# Returns
- `Vector{String}`: Written fixture paths with `SHA256SUMS` last.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           files = EpiAwareSkills.GrowthRateEstimationFixtures.generate(dir)
           endswith(last(files), "SHA256SUMS")
       end
true
```
"""
function generate(dir::AbstractString; seed_salt::Integer = 0)::Vector{String}
    data_dir = joinpath(dir, "data")
    t1_dir = joinpath(dir, "reference", "tier1")
    t2_dir = joinpath(dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(t1_dir)
    mkpath(t2_dir)

    gi_pmf = Float64.(censored_pmf(Gamma(6.25, 0.8), 14; lag_start = 1))
    w_obs_pmf = Float64.(censored_pmf(Gamma(1.5, 0.7), 5; lag_start = 0))
    w_rep_pmf = Float64.(censored_pmf(Gamma(3.2, 1.3), 10; lag_start = 0))

    rng = MersenneTwister(_COMMITTED_SEED + Int(seed_salt))
    g1 = _build_g1(rng, gi_pmf, w_obs_pmf)
    g2 = _build_g2(rng, gi_pmf, w_obs_pmf, w_rep_pmf)
    g3 = _build_g3()

    written = String[]
    for (fname, hdr, rws) in (
            ("G1_overdispersed_changing_growth.csv", g1.header, g1.rows),
            ("G2_realtime_truncated_growth.csv", g2.header, g2.rows),
            (
                "G3_wallinga_lipsitch_conversion.csv",
                g3.conv_header,
                g3.conv_rows,
            ),
            ("G3_gi_pmf.csv", g3.pmf_header, g3.pmf_rows),
        )
        push!(
            written,
            write_csv(
                joinpath(data_dir, fname),
                String.(split(hdr, ',')),
                [split(r, ',') for r in rws],
            ),
        )
    end

    manifest = Dict{String, Any}(
        "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
        "skill" => "growth-rate-estimation",
        "conventions" => Dict{String, Any}(
            "growth_rate_units" => "per day (natural log scale; latent r_t = " *
                "log(I_t / I_{t-1}))",
            "doubling_time_formula" => "ln(2) / r(t) (report r(t) directly " *
                "when 95% CI spans 0)",
            "gi_indexing" => "lag-1-first (g_0 = 0, lags 1..L summing to 1)",
            "obs_delay_indexing" => "lag-0-first (lags 0..D summing to 1)",
            "wallinga_lipsitch_formula" => "R = 1 / sum_{l=1..L} g_l * " *
                "exp(-r * l)",
        ),
        "fixtures" => Any[
            Dict{String, Any}(
                "id" => "G1_overdispersed_changing_growth",
                "file" => "data/G1_overdispersed_changing_growth.csv",
                "rows" => length(g1.rows),
                "gi_pmf_lag1" => round.(gi_pmf; digits = 6),
                "obs_delay_pmf_lag0" => round.(w_obs_pmf; digits = 6),
                "trigger" => "Mandatory baseline for changing growth rate " *
                    "and overdispersion",
            ),
            Dict{String, Any}(
                "id" => "G2_realtime_truncated_growth",
                "file" => "data/G2_realtime_truncated_growth.csv",
                "rows" => length(g2.rows),
                "gi_pmf_lag1" => round.(gi_pmf; digits = 6),
                "obs_delay_pmf_lag0" => round.(w_obs_pmf; digits = 6),
                "reporting_delay_pmf_lag0" => round.(w_rep_pmf; digits = 6),
                "trigger" => "Real-time right-truncated count stream at " *
                    "observation cutoff",
            ),
            Dict{String, Any}(
                "id" => "G3_wallinga_lipsitch_conversion",
                "file" => "data/G3_wallinga_lipsitch_conversion.csv",
                "pmf_file" => "data/G3_gi_pmf.csv",
                "rows" => length(g3.conv_rows),
                "trigger" => "Converting estimated r(t) to R(t) via discrete " *
                    "generation interval",
            ),
        ],
    )
    t1 = _build_tier1()
    t1["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    g1.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    g2.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    g3.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    push!(written, save_json(joinpath(data_dir, "manifest.json"), manifest))
    push!(written, save_json(joinpath(t1_dir, "tier1_checks.json"), t1))
    push!(
        written,
        save_json(
            joinpath(t2_dir, "G1_overdispersed_changing_growth.json"),
            g1.tier2
        )
    )
    push!(
        written,
        save_json(
            joinpath(t2_dir, "G2_realtime_truncated_growth.json"),
            g2.tier2
        )
    )
    push!(
        written,
        save_json(
            joinpath(t2_dir, "G3_wallinga_lipsitch_conversion.json"),
            g3.tier2
        )
    )

    push!(written, write_sha256sums(dir))
    return written
end

end
