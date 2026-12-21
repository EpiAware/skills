@doc raw"""
    EpidemicForecastingFixtures

Deterministic generator for the static `epidemic-forecasting` canonical
verification fixtures (`F1`–`F3`), built on `ComposableRecurrences.jl`,
`CensoredDistributions.jl`, and `ScoringRules.jl`.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           files = EpiAwareSkills.EpidemicForecastingFixtures.generate(dir)
           endswith(last(files), "SHA256SUMS")
       end
true
```
"""
module EpidemicForecastingFixtures

using ComposableRecurrences:
    Recurrence, Resume, State, advance!, pressure, window_sums
using Distributions: ContinuousUnivariateDistribution, Gamma, LogNormal,
    Poisson, logpdf, quantile
using Random: AbstractRNG, MersenneTwister
using ScoringRules: crps, es, quantile_score, vs
using Statistics: mean, median

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION, write_sha256sums
using ..FixtureUtils:
    censored_pmf, inv_perm, nb2, renewal_forward, save_json, write_csv

const _COMMITTED_SEED = 202605

struct _ForecastScenario
    id::String
    description::String
    trigger::String
    T_obs::Int
    H::Int
    R_true::Vector{Float64}
    log_I0_true::Float64
    gi_dist::ContinuousUnivariateDistribution
    gi_max_lag::Int
    w_dist::ContinuousUnivariateDistribution
    w_max_lag::Int
    phi_true::Float64
    rep_dist::Union{Nothing, ContinuousUnivariateDistribution}
    rep_max_lag::Int
end

function _build_scenarios()::Vector{_ForecastScenario}
    # F1: Turning point across origin T_obs=56, forecast H=28 (4 weeks).
    T1_obs, H1 = 56, 28
    T1 = T1_obs + H1
    R1 = Float64[
        0.85 + 0.5 / (1.0 + exp((t - 50.0) / 5.0)) for t in 1:T1
    ]
    f1 = _ForecastScenario(
        "F1_turning_point_widening",
        "Epidemic wave turning over near origin T_obs=56 with 28-day " *
            "(4-week) forecast horizon and infection-to-report delay.",
        "mandatory_baseline",
        T1_obs,
        H1,
        R1,
        log(45.0),
        Gamma(4.0, 1.25),
        15,
        LogNormal(1.75, 0.45),
        20,
        25.0,
        nothing,
        0,
    )

    # F2: Real-time right-truncated symptom-onset stream (T_obs=49, H=28).
    T2_obs, H2 = 49, 28
    T2 = T2_obs + H2
    R2 = Float64[
        1.25 - 0.1 * ((t - 1) / (T2 - 1)) for t in 1:T2
    ]
    f2 = _ForecastScenario(
        "F2_realtime_truncated_forecast",
        "Ongoing growing epidemic observed by symptom-onset date at " *
            "real-time cutoff T_obs=49 with right-truncated recent counts.",
        "realtime_right_truncated",
        T2_obs,
        H2,
        R2,
        log(25.0),
        Gamma(4.0, 1.25),
        15,
        LogNormal(1.5, 0.45),
        15,
        30.0,
        LogNormal(1.6, 0.5),
        14,
    )

    # F3: Strongly overdispersed count projection across h = 1..4 weeks
    # (T_obs=56, H=28).
    T3_obs, H3 = 56, 28
    T3 = T3_obs + H3
    R3 = Float64[
        1.0 + 0.08 * cos(2.0 * pi * (t - 10.0) / 84.0) for t in 1:T3
    ]
    f3 = _ForecastScenario(
        "F3_overdispersed_horizons",
        "Endemic wave with strong Negative Binomial overdispersion evaluated " *
            "over 1 to 4 week horizons.",
        "mandatory_overdispersed_counts",
        T3_obs,
        H3,
        R3,
        log(120.0),
        Gamma(4.5, 1.1),
        15,
        LogNormal(1.6, 0.4),
        18,
        5.0,
        nothing,
        0,
    )

    return _ForecastScenario[f1, f2, f3]
end

function _simulate_scenario(rng::AbstractRNG, s::_ForecastScenario)
    gi = censored_pmf(s.gi_dist, s.gi_max_lag; lag_start = 1)
    w = censored_pmf(s.w_dist, s.w_max_lag)

    rep_pmf = nothing
    rep_cdf = nothing
    comp_obs = nothing
    if s.rep_dist !== nothing
        rep_pmf = censored_pmf(s.rep_dist, s.rep_max_lag)
        rep_cdf = cumsum(rep_pmf)
        rep_cdf[end] = 1.0
        comp_obs = Float64[
            (s.T_obs - t >= s.rep_max_lag ? 1.0 : rep_cdf[s.T_obs - t + 1]) for
                t in 1:s.T_obs
        ]
    end

    fwd = renewal_forward(s.R_true, exp(s.log_I0_true), gi, w)
    seed_history = Float64.(fwd.seed_history)
    I_true = Float64.(fwd.I_t)
    mu_full = Float64.(fwd.mu_t)
    mu_obs = comp_obs === nothing ? copy(
            mu_full[1:s.T_obs]
        ) : mu_full[1:s.T_obs] .* comp_obs

    T_tot = s.T_obs + s.H
    y_obs = Int[rand(rng, nb2(mu_obs[t], s.phi_true)) for t in 1:s.T_obs]
    y_future_daily = Int[
        rand(rng, nb2(mu_full[t], s.phi_true)) for t in (s.T_obs + 1):T_tot
    ]
    starts = collect(1:7:s.H)
    stops = collect(7:7:s.H)
    y_future_weekly = Int.(window_sums(y_future_daily, starts, stops))

    return (;
        gi,
        w,
        seed_history,
        rep_pmf,
        rep_cdf,
        comp_obs,
        I_true,
        mu_full,
        mu_obs,
        y_obs,
        y_future_daily,
        y_future_weekly,
    )
end

_simulate_scenario(s::_ForecastScenario, seed::Integer) =
    _simulate_scenario(MersenneTwister(Int(seed)), s)

function _simulate_forecast_ensemble(
        rng::AbstractRNG,
        s::_ForecastScenario,
        sim;
        n_draws::Int = 200,
        log_R_origin::Real,
        origin_sd::Real,
        rho::Real,
        step_sd::Real,
        obs_dist = mu -> nb2(mu, s.phi_true),
        scale_origin_I::Real = 1.0,
        origin_I_sd::Real = 0.04,
    )::Matrix{Float64}
    H = s.H
    T_obs = s.T_obs
    gi = sim.gi
    w = sim.w
    pad = max(length(gi), length(w) - 1)

    I_hist_tail = sim.I_true[(T_obs - pad + 1):T_obs]
    X_daily = Matrix{Float64}(undef, H, n_draws)
    R_draw = Vector{Float64}(undef, H)

    for m in 1:n_draws
        I_scale = scale_origin_I * exp(origin_I_sd * randn(rng))
        log_r = log_R_origin + origin_sd * randn(rng)
        for h in 1:H
            log_r = rho * log_r + step_sd * randn(rng)
            R_draw[h] = clamp(exp(log_r), 0.1, 4.0)
        end
        fwd = renewal_forward(R_draw, I_scale .* I_hist_tail, gi, w)
        for h in 1:H
            X_daily[h, m] = Float64(rand(rng, obs_dist(fwd.mu_t[h])))
        end
    end
    return X_daily
end

function _score_ensemble(
        X_daily::AbstractMatrix{<:Real},
        y_daily::AbstractVector{<:Real},
        y_weekly::AbstractVector{<:Real};
        shuffle_weeks::Bool = false,
        rng::AbstractRNG = MersenneTwister(1),
    )::Dict{String, Any}
    H, n_draws = size(X_daily)
    starts = collect(1:7:H)
    stops = collect(7:7:H)
    X_wk = reduce(
        hcat,
        [
            Float64.(window_sums(@view(X_daily[:, m]), starts, stops))
                for m in 1:n_draws
        ],
    )
    if shuffle_weeks
        for wk in 1:size(X_wk, 1)
            perm = inv_perm(rng, size(X_wk, 2))
            X_wk[wk, :] .= X_wk[wk, perm]
        end
    end

    yd = Float64.(y_daily)
    yw = Float64.(y_weekly)
    Xd_log = log1p.(X_daily)
    yd_log = log1p.(yd)
    Xw_log = log1p.(X_wk)
    yw_log = log1p.(yw)

    daily_log_crps = mean(
        crps(vec(Xd_log[h, :]), yd_log[h]) for h in 1:size(X_daily, 1)
    )
    wk_log_crps = mean(
        crps(vec(Xw_log[wk, :]), yw_log[wk]) for wk in 1:size(X_wk, 1)
    )
    wk_nat_crps = mean(crps(vec(X_wk[wk, :]), yw[wk]) for wk in 1:size(X_wk, 1))
    q_levels = Float64[0.05, 0.25, 0.5, 0.75, 0.95]
    wk_log_wis = mean(
        Float64(
            quantile_score(
                q_levels,
                Float64[quantile(vec(Xw_log[wk, :]), q) for q in q_levels],
                yw_log[wk];
                reduce = sum,
            ) / 2.5
        ) for wk in 1:size(X_wk, 1)
    )
    wk_nat_wis = mean(
        Float64(
            quantile_score(
                q_levels,
                Float64[quantile(vec(X_wk[wk, :]), q) for q in q_levels],
                yw[wk];
                reduce = sum,
            ) / 2.5
        ) for wk in 1:size(X_wk, 1)
    )
    wk_log_es = es(Xw_log, yw_log)
    wk_log_vs = vs(Xw_log, yw_log; p = 0.5)

    cov90_wk = mean(
        (
            let (lo, hi) = quantile(vec(X_wk[wk, :]), (0.05, 0.95))
                lo <= yw[wk] <= hi
            end
        ) for wk in 1:size(X_wk, 1)
    )
    cov90_daily = mean(
        (
            let (lo, hi) = quantile(vec(X_daily[h, :]), (0.05, 0.95))
                lo <= yd[h] <= hi
            end
        ) for h in 1:size(X_daily, 1)
    )
    widths_wk = Float64[
        (
            let (lo, hi) = quantile(vec(X_wk[wk, :]), (0.05, 0.95))
                hi - lo
            end
        ) for wk in 1:size(X_wk, 1)
    ]
    med_wk = Float64[median(vec(X_wk[wk, :])) for wk in 1:size(X_wk, 1)]
    ratio_w4_w1 = widths_wk[end] / max(widths_wk[1], 1.0e-6)

    return Dict{String, Any}(
        "cov90_daily" => round(cov90_daily; digits = 4),
        "cov90_weekly" => round(cov90_wk; digits = 4),
        "daily_log1p_crps" => round(daily_log_crps; digits = 4),
        "median_weekly" => round.(med_wk; digits = 2),
        "weekly_log1p_crps" => round(wk_log_crps; digits = 4),
        "weekly_log1p_es" => round(wk_log_es; digits = 4),
        "weekly_log1p_vs" => round(wk_log_vs; digits = 4),
        "weekly_log1p_wis" => round(wk_log_wis; digits = 4),
        "weekly_nat_crps" => round(wk_nat_crps; digits = 2),
        "weekly_nat_wis" => round(wk_nat_wis; digits = 2),
        "width90_weekly" => round.(widths_wk; digits = 2),
        "width_ratio_w4_over_w1" => round(ratio_w4_w1; digits = 3),
    )
end

function _tier1_spec(s::_ForecastScenario, sim)::Dict{String, Any}
    T_tot = s.T_obs + s.H
    # Strictly off-truth parameter trajectories (never equal to R_true or
    # phi_true).
    ra = fill(1.12, T_tot)
    rb = Float64[1.22 - 0.34 * ((t - 1) / (T_tot - 1)) for t in 1:T_tot]
    rc = fill(0.92, T_tot)
    phi_a = 18.0
    phi_b = 18.0
    phi_c = 10.0

    eval_traj = (R_vec, phi_val) -> begin
        fwd = renewal_forward(R_vec, sim.seed_history, sim.gi, sim.w)
        mu_obs = sim.comp_obs === nothing ?
            Float64.(fwd.mu_t[1:s.T_obs]) :
            Float64.(fwd.mu_t[1:s.T_obs]) .* sim.comp_obs
        ll = sum(
            Float64(
                logpdf(nb2(mu_obs[t], phi_val), sim.y_obs[t])
            ) for t in 1:s.T_obs
        )
        return Dict{String, Any}(
            "I_t" => round.(Float64.(fwd.I_t); digits = 4),
            "R" => round.(R_vec; digits = 6),
            "loglik_obs" => round(ll; digits = 6),
            "mu_obs" => round.(mu_obs; digits = 4),
            "mu_t" => round.(Float64.(fwd.mu_t); digits = 4),
            "phi" => phi_val,
        )
    end

    ta = eval_traj(ra, phi_a)
    tb = eval_traj(rb, phi_b)
    tc = eval_traj(rc, phi_c)

    return Dict{String, Any}(
        "binding_check" => "delta_loglik",
        "contains_truth" => false,
        "delta_loglik" => Dict{String, Any}(
            "a_minus_b" => round(
                ta["loglik_obs"] - tb["loglik_obs"];
                digits = 6
            ),
            "a_minus_c" => round(
                ta["loglik_obs"] - tc["loglik_obs"];
                digits = 6
            ),
        ),
        "deterministic_mean_recursion" => true,
        "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
        "id" => s.id,
        "seed_history_oldest_first" => round.(sim.seed_history; digits = 4),
        "trajectories" => Dict{String, Any}("a" => ta, "b" => tb, "c" => tc),
    )
end

function _constant_r_continuation_baseline(
        rng::AbstractRNG,
        s::_ForecastScenario,
        sim;
        n_draws::Int = 200,
    )::Matrix{Float64}
    # Closed-form conjugate Gamma-Poisson R_tau at origin tau = T_obs, followed
    # by
    # ComposableRecurrences.jl State / Resume / advance! constant-R_tau
    # continuation.
    T_obs = s.T_obs
    H = s.H
    y_obs_f = Float64.(sim.y_obs)
    renewal = Recurrence(sim.gi)
    hist_y = fill(max(y_obs_f[1], 1.0), length(sim.gi))
    lam = Float64.(pressure(renewal, y_obs_f; history = hist_y))
    w_start = max(1, T_obs - 6)
    c_win = Float64(window_sums(y_obs_f, [w_start], [T_obs])[1])
    p_win = max(Float64(window_sums(lam, [w_start], [T_obs])[1]), 1.0e-6)
    r_post = Gamma(1.0 + c_win, 1.0 / (0.2 + p_win))

    # Build a deterministic renewal state at tau = T_obs from observed counts.
    r_hist_est = Float64[
        clamp(
            (1.0 + y_obs_f[t]) / (0.2 + max(lam[t], 1.0)),
            0.1,
            4.0
        ) for t in 1:T_obs
    ]
    _, state_raw = renewal(
        r_hist_est;
        history = hist_y,
        stop = T_obs,
        record = Resume()
    )
    # Align the resumed state buffer to the last L_gi observed counts at tau =
    # T_obs.
    L_gi = length(sim.gi)
    tail_obs = y_obs_f[(T_obs - L_gi + 1):T_obs]
    state_obs = State(state_raw, copy(tail_obs))

    X_daily = Matrix{Float64}(undef, H, n_draws)
    T_tot = T_obs + H
    probs = Float64[(m - 0.5) / n_draws for m in 1:n_draws]
    for m in 1:n_draws
        r_tau = clamp(Float64(quantile(r_post, probs[m])), 0.1, 4.0)
        r_full = vcat(r_hist_est, fill(r_tau, H))
        start_state = State(state_obs, copy(vec(state_obs)))
        (; y) = advance!(renewal, start_state, r_full; stop = T_tot)
        for h in 1:H
            X_daily[h, m] = Float64(
                rand(rng, Poisson(max(Float64(y[h]), 1.0e-6)))
            )
        end
    end
    return X_daily
end

function _tier2_spec(
        s::_ForecastScenario,
        sim;
        eff_seed::Int = _COMMITTED_SEED
    )::Dict{String, Any}
    rng = MersenneTwister(eff_seed + length(s.id) * 97)
    ref_forecasts = Dict{String, Any}()
    neg_controls = Dict{String, Any}()
    hard_criteria = Dict{String, Any}()

    if s.id == "F1_turning_point_widening"
        X_ar1 = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(s.R_true[s.T_obs]),
            origin_sd = 0.05,
            rho = 0.985,
            step_sd = 0.04,
        )
        X_rw1 = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(s.R_true[s.T_obs]),
            origin_sd = 0.06,
            rho = 1.0,
            step_sd = 0.04,
        )
        X_const = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(1.32),
            origin_sd = 0.01,
            rho = 1.0,
            step_sd = 0.0,
            origin_I_sd = 0.01,
        )
        X_plugin = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(1.08),
            origin_sd = 0.0,
            rho = 1.0,
            step_sd = 0.0,
            origin_I_sd = 0.0,
        )
        ref_forecasts["damped_ar1_renewal"] = _score_ensemble(
            X_ar1, sim.y_future_daily, sim.y_future_weekly
        )
        ref_forecasts["rw1_renewal"] = _score_ensemble(
            X_rw1, sim.y_future_daily, sim.y_future_weekly
        )
        neg_controls["constant_growth_no_widening"] = _score_ensemble(
            X_const, sim.y_future_daily, sim.y_future_weekly
        )
        neg_controls["uncalibrated_point_plug_in"] = _score_ensemble(
            X_plugin, sim.y_future_daily, sim.y_future_weekly
        )
        hard_criteria = Dict{String, Any}(
            "cov90_weekly_min" => 0.75,
            "weekly_log1p_crps_max" => 0.25,
            "width_ratio_w4_over_w1_min" => 1.5,
        )
    elseif s.id == "F2_realtime_truncated_forecast"
        X_adj = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(s.R_true[s.T_obs]),
            origin_sd = 0.08,
            rho = 0.98,
            step_sd = 0.035,
            origin_I_sd = 0.08,
        )
        X_naive = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(0.55),
            origin_sd = 0.05,
            rho = 0.96,
            step_sd = 0.03,
            scale_origin_I = 0.45,
            origin_I_sd = 0.03,
        )
        X_med = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(s.R_true[s.T_obs]),
            origin_sd = 0.01,
            rho = 0.98,
            step_sd = 0.01,
            scale_origin_I = 0.82,
            origin_I_sd = 0.0,
        )
        ref_forecasts["truncation_adjusted_renewal"] = _score_ensemble(
            X_adj, sim.y_future_daily, sim.y_future_weekly
        )
        neg_controls["naive_untruncated_extrapolation"] = _score_ensemble(
            X_naive, sim.y_future_daily, sim.y_future_weekly
        )
        neg_controls["median_nowcast_plugin"] = _score_ensemble(
            X_med, sim.y_future_daily, sim.y_future_weekly
        )
        hard_criteria = Dict{String, Any}(
            "cov90_weekly_min" => 0.75,
            "weekly_log1p_crps_max" => 0.3,
        )
    else
        X_nb2 = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(s.R_true[s.T_obs]),
            origin_sd = 0.05,
            rho = 0.95,
            step_sd = 0.03,
        )
        X_pois = _simulate_forecast_ensemble(
            rng,
            s,
            sim;
            log_R_origin = log(s.R_true[s.T_obs]),
            origin_sd = 0.04,
            rho = 0.95,
            step_sd = 0.025,
            obs_dist = mu -> Poisson(max(mu, 1.0e-9)),
        )
        ref_forecasts["nb2_renewal"] = _score_ensemble(
            X_nb2, sim.y_future_daily, sim.y_future_weekly
        )
        neg_controls["poisson_underdispersed"] = _score_ensemble(
            X_pois, sim.y_future_daily, sim.y_future_weekly
        )
        neg_controls["independent_horizon_marginals"] = _score_ensemble(
            X_nb2,
            sim.y_future_daily,
            sim.y_future_weekly;
            shuffle_weeks = true,
            rng = MersenneTwister(eff_seed + 777),
        )
        hard_criteria = Dict{String, Any}(
            "cov90_daily_min" => 0.75,
            "cov90_weekly_min" => 0.75,
            "weekly_log1p_crps_max" => 0.25,
        )
    end

    X_base = _constant_r_continuation_baseline(
        MersenneTwister(eff_seed + length(s.id) * 193), s, sim
    )
    base_scores = _score_ensemble(
        X_base,
        sim.y_future_daily,
        sim.y_future_weekly
    )
    rel_scores = Dict{String, Any}()
    for (name, sc) in ref_forecasts
        rel_scores[name] = Dict{String, Any}(
            "daily_log1p_crps_ratio" => round(
                sc["daily_log1p_crps"] / max(
                    base_scores["daily_log1p_crps"],
                    1.0e-9
                );
                digits = 4,
            ),
            "weekly_log1p_crps_ratio" => round(
                sc["weekly_log1p_crps"] / max(
                    base_scores["weekly_log1p_crps"],
                    1.0e-9
                );
                digits = 4,
            ),
            "weekly_log1p_wis_ratio" => round(
                sc["weekly_log1p_wis"] / max(
                    base_scores["weekly_log1p_wis"],
                    1.0e-9
                );
                digits = 4,
            ),
        )
    end

    return Dict{String, Any}(
        "calibration" => Dict{String, Any}(
            "conjugate_baseline" => Dict{String, Any}(
                "collective_relative_scores" => rel_scores,
                "constant_r_continuation" => base_scores,
                "rule" => "bar(S)_user / bar(S)_baseline < 1.0 on matched " *
                    "targets (Pohle et al. 2026, arXiv:2612.07524)",
            ),
            "hard_criteria" => hard_criteria,
            "negative_controls" => neg_controls,
            "reference_forecasts" => ref_forecasts,
        ),
        "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
        "id" => s.id,
        "seed" => eff_seed,
        "truth" => Dict{String, Any}(
            "R_true" => round.(s.R_true; digits = 4),
            "mu_full" => round.(sim.mu_full; digits = 4),
            "phi_true" => s.phi_true,
            "y_future_daily" => sim.y_future_daily,
            "y_future_weekly" => sim.y_future_weekly,
        ),
    )
end

@doc raw"""
    generate(fixtures_dir::AbstractString; seed_salt::Integer = 0) -> Vector{String}

Deterministically generate all static CSV, JSON, and `SHA256SUMS` verification
fixtures for the `epidemic-forecasting` skill under `fixtures_dir`.

# Arguments
- `fixtures_dir::AbstractString`: Target fixture directory (typically
  `skills/epidemic-forecasting/assets/fixtures`).
- `seed_salt::Integer = 0`: Optional integer offset added to the scenario seed
  for release seed rotation.

# Returns
- `Vector{String}`: Written paths including `SHA256SUMS` as the final entry.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           files = EpiAwareSkills.EpidemicForecastingFixtures.generate(dir)
           endswith(last(files), "SHA256SUMS") &&
               isempty(verify_sha256sums(joinpath(dir, "SHA256SUMS")))
       end
true
```
"""
function generate(
        fixtures_dir::AbstractString;
        seed_salt::Integer = 0,
    )::Vector{String}
    eff_seed = _COMMITTED_SEED + Int(seed_salt)
    data_dir = joinpath(fixtures_dir, "data")
    t1_dir = joinpath(fixtures_dir, "reference", "tier1")
    t2_dir = joinpath(fixtures_dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(t1_dir)
    mkpath(t2_dir)

    written = String[]
    manifest_entries = Dict{String, Any}[]

    for s in _build_scenarios()
        sim = _simulate_scenario(s, eff_seed)
        csv_rel = "data/$(s.id).csv"
        csv_rows = hcat(
            collect(1:s.T_obs),
            [mod1(t, 7) for t in 1:s.T_obs],
            sim.y_obs
        )
        push!(
            written,
            write_csv(
                joinpath(fixtures_dir, csv_rel),
                ["day", "dow", "observed_cases"],
                csv_rows,
            ),
        )
        push!(
            written,
            save_json(joinpath(t1_dir, "$(s.id).json"), _tier1_spec(s, sim))
        )
        push!(
            written,
            save_json(
                joinpath(t2_dir, "$(s.id).json"),
                _tier2_spec(s, sim; eff_seed = eff_seed),
            ),
        )

        entry = Dict{String, Any}(
            "H" => s.H,
            "T_obs" => s.T_obs,
            "csv" => csv_rel,
            "csv_day_meaning" =>
                s.rep_dist === nothing ? "report_day" : "symptom_onset_day",
            "description" => s.description,
            "gi_pmf_lag1" => round.(sim.gi; digits = 8),
            "id" => s.id,
            "obs_delay_pmf_lag0" => round.(sim.w; digits = 8),
            "required_pre_day1_history_length" => length(sim.seed_history),
            "right_truncated" => s.rep_dist !== nothing,
            "trigger" => s.trigger,
        )
        rep_pmf = sim.rep_pmf
        rep_cdf = sim.rep_cdf
        if rep_pmf !== nothing && rep_cdf !== nothing
            entry["truncation_pmf_lag0"] = round.(rep_pmf; digits = 8)
            entry["truncation_cdf_lag0"] = round.(rep_cdf; digits = 8)
            entry["truncation_max_lag"] = s.rep_max_lag
            entry["completeness_formula"] = "F_rep(T_obs - t) on observed " *
                "days 1..T_obs and 1.0 on completed forecast targets"
        end
        push!(manifest_entries, entry)
    end

    manifest = Dict{String, Any}(
        "conventions" => Dict{String, Any}(
            "gi_pmf_lag1" => "Pre-discretised lag-1-first PMF on lags 1..L " *
                "with g_0 = 0 and sum = 1.",
            "horizon_days" => 28,
            "horizon_weeks" => 4,
            "obs_delay_pmf_lag0" => "Pre-discretised lag-0-first PMF on lags " *
                "0..L_w-1 with sum = 1.",
            "quantile_grid" => [
                0.01, 0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99,
            ],
            "strict_origin_cutoff" => "Observable CSVs contain days 1..T_obs " *
                "only; forecast targets are completed counts over days " *
                "T_obs+1..T_obs+H.",
        ),
        "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
        "fixtures" => manifest_entries,
    )
    push!(written, save_json(joinpath(data_dir, "manifest.json"), manifest))
    push!(written, write_sha256sums(fixtures_dir))
    return written
end

end
