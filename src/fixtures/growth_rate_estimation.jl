# Deterministic generator for `skills/growth-rate-estimation/assets/fixtures/`.
# Produces three compact static CSV fixtures (`G1`–`G3` plus `G3_gi_pmf.csv`),
# observable `manifest.json`, off-truth Tier 1 checks, held-out Tier 2
# benchmarks and negative controls, and a `SHA256SUMS` checksum manifest.

"""
    GrowthRateEstimationFixtures

Internal deterministic generator for the `growth-rate-estimation` skill
canonical fixtures (`G1`–`G3`) under
`skills/growth-rate-estimation/assets/fixtures/`.
"""
module GrowthRateEstimationFixtures

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION, write_sha256sums
using Distributions: Gamma, NegativeBinomial, cdf, logpdf
using JSON: JSON
using LinearAlgebra: Symmetric, cholesky, diag, dot, eigen
using Printf: @sprintf
using Random: MersenneTwister
using Statistics: mean, std

const _COMMITTED_SEED = 2026052
const _MONTH_DAYS_2024 = (31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)

function _iso_date_2024(day_idx::Int)::String
    d = day_idx
    month = 1
    while month <= 12 && d > _MONTH_DAYS_2024[month]
        d -= _MONTH_DAYS_2024[month]
        month += 1
    end
    return @sprintf("2024-%02d-%02d", month, d)
end

function _round4(x::Float64)::Float64
    return round(x; digits = 4)
end

function _round6(x::Float64)::Float64
    return round(x; digits = 6)
end

function _write_json_file(path::AbstractString, obj)
    raw = JSON.json(obj, 2)::String
    write(path, raw, '\n')
    return path
end

function _write_csv(path::AbstractString, header::String, rows::Vector{String})
    open(path, "w") do io
        println(io, header)
        for row in rows
            println(io, row)
        end
    end
    return path
end

function _nb2_sample(rng::MersenneTwister, mu::Float64, phi::Float64)::Int
    p = phi / (phi + max(mu, 1.0e-8))
    return rand(rng, NegativeBinomial(phi, p))
end

function _nb2_loglik(y::Vector{Int}, mu::Vector{Float64}, phi::Float64)::Float64
    ll = 0.0
    for i in eachindex(y, mu)
        m = max(mu[i], 1.0e-10)
        p = phi / (phi + m)
        ll += logpdf(NegativeBinomial(phi, p), y[i])
    end
    return ll
end

function _poisson_loglik(y::Vector{Int}, mu::Vector{Float64})::Float64
    ll = 0.0
    for i in eachindex(y, mu)
        m = max(mu[i], 1.0e-10)
        ll += y[i] * log(m) - m - sum(log(k) for k in 1:y[i]; init = 0.0)
    end
    return ll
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
        y::Vector{Int},
        completeness::Vector{Float64};
        obs_model::Symbol = :nb,
    )
    T = length(y)
    sigma_grid = (0.008, 0.015, 0.025, 0.04, 0.065)
    phi_grid = obs_model == :nb ? (4.0, 6.0, 8.0, 12.0, 20.0) : (Inf,)

    best_lml = -Inf
    best_eta = zeros(Float64, T)
    best_cov = zeros(Float64, T, T)
    best_sigma = 0.02
    best_phi = obs_model == :nb ? 8.0 : Inf

    for sigma_r in sigma_grid
        P = _rw2_precision(T, sigma_r)
        # Log determinant of RW2 precision (T - 2 rank + weak initial ridge).
        ev_p = eigen(Symmetric(P)).values
        ldet_p = sum(log(max(v, 1.0e-12)) for v in ev_p)

        for phi in phi_grid
            eta = Float64[log(max((y[t] + 0.5) / max(completeness[t], 0.05), 1.0)) for t in 1:T]
            for _ in 1:30
                mu = Float64[completeness[t] * exp(clamp(eta[t], -10.0, 14.0)) for t in 1:T]
                grad_ll = Vector{Float64}(undef, T)
                w_diag = Vector{Float64}(undef, T)
                if obs_model == :nb
                    for t in 1:T
                        denom = phi + mu[t]
                        grad_ll[t] = phi * (y[t] - mu[t]) / denom
                        w_diag[t] = max(phi * (phi + y[t]) * mu[t] / (denom^2), 1.0e-8)
                    end
                else
                    for t in 1:T
                        grad_ll[t] = y[t] - mu[t]
                        w_diag[t] = max(mu[t], 1.0e-8)
                    end
                end
                g = grad_ll - P * eta
                H = copy(P)
                for t in 1:T
                    H[t, t] += w_diag[t]
                end
                step = cholesky(Symmetric(H)) \ g
                eta .+= step
                maximum(abs, step) < 1.0e-9 && break
            end

            mu = Float64[completeness[t] * exp(clamp(eta[t], -10.0, 14.0)) for t in 1:T]
            H = copy(P)
            for t in 1:T
                w = obs_model == :nb ?
                    phi * (phi + y[t]) * mu[t] / ((phi + mu[t])^2) : mu[t]
                H[t, t] += max(w, 1.0e-8)
            end
            F_h = cholesky(Symmetric(H))
            ldet_h = 2.0 * sum(log.(diag(F_h.U)))
            ll = obs_model == :nb ? _nb2_loglik(y, mu, phi) : _poisson_loglik(y, mu)
            lprior = -0.5 * dot(eta, P * eta) + 0.5 * ldet_p
            lml = ll + lprior - 0.5 * ldet_h

            if lml > best_lml
                best_lml = lml
                best_eta = copy(eta)
                best_cov = inv(F_h)
                best_sigma = sigma_r
                best_phi = phi
            end
        end
    end

    r_hat = Float64[best_eta[t] - best_eta[t - 1] for t in 2:T]
    r_sd = Float64[
        sqrt(max(best_cov[t, t] + best_cov[t - 1, t - 1] - 2.0 * best_cov[t, t - 1], 1.0e-12))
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

function _wallinga_lipsitch_discrete(r::Float64, pmf::Vector{Float64}; lag_start::Int = 1)::Float64
    denom = 0.0
    for (idx, g) in enumerate(pmf)
        lag = lag_start + idx - 1
        denom += g * exp(-r * lag)
    end
    return 1.0 / denom
end

function _build_g1(rng::MersenneTwister)
    T = 70
    phi_true = 8.0
    # Smoothly changing growth rate: positive (+0.11) -> peak (0 at t=35) -> decline (-0.07).
    r_true = Float64[0.02 + 0.09 * cos(pi * (t - 1) / 55.0) for t in 2:T]
    log_mu = Vector{Float64}(undef, T)
    log_mu[1] = log(45.0)
    for t in 2:T
        log_mu[t] = log_mu[t - 1] + r_true[t - 1]
    end
    mu_true = exp.(log_mu)
    y = Int[_nb2_sample(rng, mu_true[t], phi_true) for t in 1:T]
    ones_comp = ones(Float64, T)

    fit_nb = _fit_rw2_smoother(y, ones_comp; obs_model = :nb)
    fit_pois = _fit_rw2_smoother(y, ones_comp; obs_model = :poisson)
    r_raw = Float64[log((y[t] + 0.5) / (y[t - 1] + 0.5)) for t in 2:T]

    rmse(est) = sqrt(mean((est .- r_true) .^ 2))
    cov95(est, sd) = mean(abs(est[i] - r_true[i]) <= 1.96 * sd[i] for i in eachindex(r_true))

    header = "day,date,cases"
    rows = String[@sprintf("%d,%s,%d", t, _iso_date_2024(t), y[t]) for t in 1:T]

    tier2 = Dict{String, Any}(
        "fixture_id" => "G1_overdispersed_changing_growth",
        "truth" => Dict{String, Any}(
            "phi_true" => phi_true,
            "r_true" => _round4.(r_true),
            "r_initial_day2" => _round4(r_true[1]),
            "r_final_day70" => _round4(r_true[end]),
        ),
        "reference_estimator" => Dict{String, Any}(
            "method" => "nb2_rw2_laplace_smoother",
            "r_rmse" => _round4(rmse(fit_nb.r_hat)),
            "r_coverage_95" => _round4(cov95(fit_nb.r_hat, fit_nb.r_sd)),
            "sigma_r_hat" => fit_nb.sigma_r,
            "phi_hat" => fit_nb.phi,
        ),
        "negative_controls" => Dict{String, Any}(
            "raw_log_ratio" => Dict{String, Any}(
                "r_rmse" => _round4(rmse(r_raw)),
                "r_sd" => _round4(std(r_raw)),
            ),
            "poisson_smoother" => Dict{String, Any}(
                "r_rmse" => _round4(rmse(fit_pois.r_hat)),
                "r_coverage_95" => _round4(cov95(fit_pois.r_hat, fit_pois.r_sd)),
            ),
        ),
        "acceptance_bands" => Dict{String, Any}(
            "max_r_rmse" => 0.04,
            "min_r_coverage_95" => 0.8,
        ),
    )
    return (; header, rows, tier2)
end

function _build_g2(rng::MersenneTwister)
    T = 56
    phi_true = 10.0
    r_const = 0.08
    mu_true = Float64[35.0 * exp(r_const * (t - 1)) for t in 1:T]

    # Discrete 0-indexed reporting delay over d = 0..10 (mean ~4.2 days).
    delay_dist = Gamma(3.2, 1.3)
    w_raw = Float64[cdf(delay_dist, d + 1.0) - cdf(delay_dist, float(d)) for d in 0:10]
    w_pmf = w_raw ./ sum(w_raw)
    F_comp = Float64[
        (T - t) >= 10 ? 1.0 : sum(w_pmf[1:((T - t) + 1)]) for t in 1:T
    ]

    y_obs = Int[_nb2_sample(rng, mu_true[t] * F_comp[t], phi_true) for t in 1:T]

    fit_adj = _fit_rw2_smoother(y_obs, F_comp; obs_model = :nb)
    fit_unadj = _fit_rw2_smoother(y_obs, ones(Float64, T); obs_model = :nb)

    # Naive OLS log-linear regression over final 14 days (ignoring right truncation).
    idx_14 = (T - 13):T
    x_14 = Float64.(1:14) .- mean(1:14)
    y_log14 = Float64[log(y_obs[t] + 0.5) for t in idx_14]
    naive_slope = dot(x_14, y_log14 .- mean(y_log14)) / dot(x_14, x_14)

    recent_idx = (T - 10):(T - 1) # last 10 transitions in r_hat (length T - 1)
    header = "day,date,observed_cases,completeness_F"
    rows = String[
        @sprintf("%d,%s,%d,%.6f", t, _iso_date_2024(t), y_obs[t], F_comp[t]) for t in 1:T
    ]

    tier2 = Dict{String, Any}(
        "fixture_id" => "G2_realtime_truncated_growth",
        "truth" => Dict{String, Any}(
            "r_true" => r_const,
            "recent_10d_mean_r" => r_const,
            "phi_true" => phi_true,
        ),
        "reference_estimator" => Dict{String, Any}(
            "method" => "completeness_adjusted_nb2_rw2_smoother",
            "recent_10d_mean_r" => _round4(mean(fit_adj.r_hat[recent_idx])),
            "full_series_mean_r" => _round4(mean(fit_adj.r_hat)),
        ),
        "negative_controls" => Dict{String, Any}(
            "naive_log_linear_14d" => Dict{String, Any}(
                "slope_r" => _round4(naive_slope),
            ),
            "unadjusted_nb_smoother" => Dict{String, Any}(
                "recent_10d_mean_r" => _round4(mean(fit_unadj.r_hat[recent_idx])),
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
    # serial interval (sd ~4.0d) demonstrating shape, SI-variance, and lag-0 bias.
    lags = collect(1:14)
    gi_raw = Float64[0.01, 0.02, 0.05, 0.07, 0.08, 0.1, 0.15, 0.2, 0.17, 0.1, 0.04, 0.01, 0.0, 0.0]
    gi_pmf = gi_raw ./ sum(gi_raw)

    si_raw = Float64[0.085, 0.08, 0.075, 0.075, 0.07, 0.07, 0.07, 0.07, 0.07, 0.07, 0.07, 0.068, 0.065, 0.062]
    si_pmf = si_raw ./ sum(si_raw)

    # Continuous Gamma matching exact discrete mean and variance of gi_pmf.
    mean_gi = sum(l * g for (l, g) in zip(lags, gi_pmf))
    var_gi = sum(((l - mean_gi)^2) * g for (l, g) in zip(lags, gi_pmf))
    theta_cont = var_gi / mean_gi
    alpha_cont = mean_gi / theta_cont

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
        r_disc = _wallinga_lipsitch_discrete(r_est, gi_pmf; lag_start = 1)
        r_lo = _wallinga_lipsitch_discrete(r_est - 1.96 * r_se, gi_pmf; lag_start = 1)
        r_hi = _wallinga_lipsitch_discrete(r_est + 1.96 * r_se, gi_pmf; lag_start = 1)
        r_si = _wallinga_lipsitch_discrete(r_est, si_pmf; lag_start = 1)
        r_lag0 = _wallinga_lipsitch_discrete(r_est, gi_pmf; lag_start = 0)
        # Continuous Gamma MGF: (1 + r * theta_cont)^alpha_cont (valid for 1 + r*theta > 0).
        r_cont = (1.0 + r_est * theta_cont)^alpha_cont
        push!(
            conversions,
            Dict{String, Any}(
                "scenario_id" => sid,
                "r_est" => r_est,
                "r_se" => r_se,
                "R_discrete_gi" => _round6(r_disc),
                "R_discrete_ci95_lo" => _round6(r_lo),
                "R_discrete_ci95_hi" => _round6(r_hi),
                "R_continuous_gamma" => _round6(r_cont),
                "R_si_substitution" => _round6(r_si),
                "R_lag0_shifted" => _round6(r_lag0),
            ),
        )
    end

    pmf_header = "lag,gi_pmf,si_pmf"
    pmf_rows = String[
        @sprintf("%d,%.8f,%.8f", l, gi_pmf[i], si_pmf[i]) for (i, l) in enumerate(lags)
    ]

    tier2 = Dict{String, Any}(
        "fixture_id" => "G3_wallinga_lipsitch_conversion",
        "gi_summary" => Dict{String, Any}(
            "mean_days" => _round4(mean_gi),
            "sd_days" => _round4(sqrt(var_gi)),
            "si_mean_days" => _round4(sum(l * g for (l, g) in zip(lags, si_pmf))),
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
    toy_y = [18, 25, 34, 42]
    toy_mu_a = [20.0, 24.0, 30.0, 38.0]
    toy_mu_b = [20.0, 26.0, 33.0, 43.0]
    delta_ll = _nb2_loglik(toy_y, toy_mu_b, 6.0) - _nb2_loglik(toy_y, toy_mu_a, 6.0)
    return Dict{String, Any}(
        "purpose" => "Off-truth deterministic MGF, doubling-time, and NB2 checks for Stage 3 Tier 1",
        "discrete_wallinga_lipsitch_toy" => Dict{String, Any}(
            "lag1_pmf" => toy_pmf,
            "R_at_r_zero" => _round6(_wallinga_lipsitch_discrete(0.0, toy_pmf; lag_start = 1)),
            "R_at_r_pos_010" => _round6(_wallinga_lipsitch_discrete(0.1, toy_pmf; lag_start = 1)),
            "R_at_r_neg_005" => _round6(_wallinga_lipsitch_discrete(-0.05, toy_pmf; lag_start = 1)),
        ),
        "doubling_time_toy" => Dict{String, Any}(
            "r" => 0.1,
            "doubling_days_at_r_010" => _round6(log(2.0) / 0.1),
        ),
        "nb2_likelihood_delta_toy" => Dict{String, Any}(
            "y" => toy_y,
            "phi" => 6.0,
            "delta_loglik_b_minus_a" => _round6(delta_ll),
        ),
    )
end

"""
    generate_growth_rate_fixtures(
        out_dir::AbstractString = joinpath(
            dirname(dirname(@__DIR__)),
            "skills",
            "growth-rate-estimation",
            "assets",
            "fixtures",
        )
    ) -> String

Generate the deterministic growth-rate and Wallinga–Lipsitch verification
fixtures (`G1`–`G3`), observable `manifest.json`, off-truth Tier 1 checks,
held-out Tier 2 benchmarks and negative controls, and `SHA256SUMS` checksum
manifest under `out_dir`.

# Arguments
- `out_dir::AbstractString`: Output fixture directory. Defaults to
  `skills/growth-rate-estimation/assets/fixtures/`.
- `seed_salt::Int = 0`: Optional integer offset added to the scenario seed for
  release seed rotation.

# Returns
- `String`: Path to the generated `SHA256SUMS` file.

# Examples
```julia
mktempdir() do dir
    sums = EpiAwareSkills.GrowthRateEstimationFixtures.generate_growth_rate_fixtures(dir)
    isfile(sums)
end
```
"""
function generate_growth_rate_fixtures(
        out_dir::AbstractString = joinpath(
            dirname(dirname(@__DIR__)),
            "skills",
            "growth-rate-estimation",
            "assets",
            "fixtures",
        );
        seed_salt::Int = 0,
    )::String
    data_dir = joinpath(out_dir, "data")
    t1_dir = joinpath(out_dir, "reference", "tier1")
    t2_dir = joinpath(out_dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(t1_dir)
    mkpath(t2_dir)

    rng = MersenneTwister(_COMMITTED_SEED + seed_salt)
    g1 = _build_g1(rng)
    g2 = _build_g2(rng)
    g3 = _build_g3()

    _write_csv(joinpath(data_dir, "G1_overdispersed_changing_growth.csv"), g1.header, g1.rows)
    _write_csv(joinpath(data_dir, "G2_realtime_truncated_growth.csv"), g2.header, g2.rows)
    _write_csv(joinpath(data_dir, "G3_wallinga_lipsitch_conversion.csv"), g3.conv_header, g3.conv_rows)
    _write_csv(joinpath(data_dir, "G3_gi_pmf.csv"), g3.pmf_header, g3.pmf_rows)

    manifest = Dict{String, Any}(
        "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
        "skill" => "growth-rate-estimation",
        "conventions" => Dict{String, Any}(
            "growth_rate_units" => "per day (natural log scale)",
            "doubling_time_formula" => "ln(2) / r(t) (report r(t) directly when 95% CI spans 0)",
            "gi_indexing" => "lag-1-first (g_0 = 0, lags 1..L summing to 1)",
            "wallinga_lipsitch_formula" => "R = 1 / sum_{l=1..L} g_l * exp(-r * l)",
        ),
        "fixtures" => Any[
            Dict{String, Any}(
                "id" => "G1_overdispersed_changing_growth",
                "file" => "data/G1_overdispersed_changing_growth.csv",
                "rows" => length(g1.rows),
                "trigger" => "Mandatory baseline for changing growth rate and overdispersion",
            ),
            Dict{String, Any}(
                "id" => "G2_realtime_truncated_growth",
                "file" => "data/G2_realtime_truncated_growth.csv",
                "rows" => length(g2.rows),
                "trigger" => "Real-time right-truncated count stream at observation cutoff",
            ),
            Dict{String, Any}(
                "id" => "G3_wallinga_lipsitch_conversion",
                "file" => "data/G3_wallinga_lipsitch_conversion.csv",
                "pmf_file" => "data/G3_gi_pmf.csv",
                "rows" => length(g3.conv_rows),
                "trigger" => "Converting estimated r(t) to R(t) via discrete generation interval",
            ),
        ],
    )
    t1 = _build_tier1()
    t1["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    g1.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    g2.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    g3.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    _write_json_file(joinpath(data_dir, "manifest.json"), manifest)
    _write_json_file(joinpath(t1_dir, "tier1_checks.json"), t1)
    _write_json_file(joinpath(t2_dir, "G1_overdispersed_changing_growth.json"), g1.tier2)
    _write_json_file(joinpath(t2_dir, "G2_realtime_truncated_growth.json"), g2.tier2)
    _write_json_file(joinpath(t2_dir, "G3_wallinga_lipsitch_conversion.json"), g3.tier2)

    return write_sha256sums(out_dir)
end

end
