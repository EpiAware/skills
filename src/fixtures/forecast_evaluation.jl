@doc raw"""
    ForecastEvaluationFixtures

Deterministic fixture generator module for the `forecast-evaluation` skill
canonical fixtures (`E0`–`E4`).
"""
module ForecastEvaluationFixtures

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION, write_sha256sums
using ..FixtureUtils: inv_draw, inv_perm, inv_randn, nb2, save_json, write_csv
using Dates: Date, Day
using Distributions: Binomial, Normal, quantile
using LinearAlgebra: norm
using Random: AbstractRNG, MersenneTwister
using ScoringRules: crps, es, quantile_score, vs
using Statistics: mean

const _ORIGIN_DATE = Date(2026, 1, 1)

_iso_date(day_of_year::Integer)::String = string(
    _ORIGIN_DATE + Day(Int(day_of_year) - 1)
)

# ScoringRules.crps provides :edf and :kde only; keep the unbiased fair
# estimator local.
function _crps_fair(dat::AbstractVector{<:Real}, y::Real)::Float64
    m = length(dat)
    t1 = mean(abs(x - y) for x in dat)
    s2 = 0.0
    @inbounds for i in 1:m, j in (i + 1):m
        s2 += 2.0 * abs(dat[i] - dat[j])
    end
    return Float64(t1 - s2 / (2.0 * m * (m - 1)))
end

function _es_fair(X::AbstractMatrix{<:Real}, y::AbstractVector{<:Real})::Float64
    m = size(X, 2)
    t1 = mean(norm(view(X, :, i) .- y) for i in 1:m)
    s2 = 0.0
    @inbounds for i in 1:m, j in (i + 1):m
        s2 += 2.0 * norm(view(X, :, i) .- view(X, :, j))
    end
    return Float64(t1 - s2 / (2.0 * m * (m - 1)))
end

function _wis_from_quantiles(
        q_levels::AbstractVector{<:Real},
        q_vals::AbstractVector{<:Real},
        y::Real
    )::Float64
    k_int = (length(q_levels) - 1) ÷ 2
    return Float64(
        quantile_score(q_levels, q_vals, y; reduce = sum) / (k_int + 0.5)
    )
end

function _discrete_bias(dat::AbstractVector{<:Real}, y::Real)::Float64
    return 1.0 - (mean(x <= y for x in dat) + mean(x <= y - 1.0 for x in dat))
end

function _czado_pit_cdf(dat::AbstractVector{<:Real}, y::Real, u::Real)::Float64
    u <= 0.0 && return 0.0
    u >= 1.0 && return 1.0
    px = mean(x <= y for x in dat)
    pxm1 = mean(x <= y - 1.0 for x in dat)
    if u <= pxm1
        return 0.0
    elseif u >= px
        return 1.0
    else
        return Float64((u - pxm1) / (px - pxm1))
    end
end

function _score_unit(X::AbstractMatrix{<:Real}, y::AbstractVector{<:Real})
    Xf = Float64.(X)
    yf = Float64.(y)
    Xl = log1p.(Xf)
    yl = log1p.(yf)
    q_levels = Float64[0.05, 0.25, 0.5, 0.75, 0.95]
    q_h1 = Float64[quantile(vec(Xf[1, :]), p) for p in q_levels]
    cs_x = vec(sum(Xf; dims = 1))
    return (
        obs = yf,
        crps_edf_by_h = Float64[
            crps(vec(Xf[h, :]), yf[h]) for h in 1:size(Xf, 1)
        ],
        crps_edf_mean = mean(crps(vec(Xf[h, :]), yf[h]) for h in 1:size(Xf, 1)),
        crps_fair_mean = mean(
            _crps_fair(vec(Xf[h, :]), yf[h]) for h in 1:size(Xf, 1)
        ),
        crps_log1p_edf_mean = mean(
            crps(vec(Xl[h, :]), yl[h]) for h in 1:size(Xf, 1)
        ),
        crps_log1p_fair_mean = mean(
            _crps_fair(vec(Xl[h, :]), yl[h]) for h in 1:size(Xf, 1)
        ),
        es_edf = es(Xf, yf),
        es_fair = _es_fair(Xf, yf),
        es_log1p_edf = es(Xl, yl),
        es_log1p_fair = _es_fair(Xl, yl),
        vs_p05 = vs(Xf, yf; p = 0.5),
        vs_log1p_p05 = vs(Xl, yl; p = 0.5),
        cum_crps_edf = crps(cs_x, sum(yf)),
        cum_crps_fair = _crps_fair(cs_x, sum(yf)),
        wis_q5_h1 = _wis_from_quantiles(q_levels, q_h1, yf[1]),
    )
end

struct _E1Task
    regime::String
    y::Vector{Float64}
    joint::Matrix{Float64}
    indep::Matrix{Float64}
    large_tuned::Matrix{Float64}
end

function _summarise_e1(tasks::AbstractVector{_E1Task}, field::Symbol)
    field in (:joint, :indep, :large_tuned) ||
        throw(ArgumentError("Unknown E1 model field: $field"))
    crps_nat = Float64[]
    crps_nat_fair = Float64[]
    crps_log = Float64[]
    crps_log_fair = Float64[]
    es_nat = Float64[]
    es_nat_fair = Float64[]
    es_log = Float64[]
    es_log_fair = Float64[]
    vs_nat = Float64[]
    vs_log = Float64[]
    cum_nat = Float64[]
    cum_nat_fair = Float64[]
    cum_log = Float64[]
    cum_log_fair = Float64[]
    for t in tasks
        X = getproperty(t, field)::Matrix{Float64}
        y = t.y
        Xl = log1p.(X)
        yl = log1p.(y)
        for h in 1:size(X, 1)
            xh = vec(X[h, :])
            xlh = vec(Xl[h, :])
            push!(crps_nat, crps(xh, y[h]))
            push!(crps_nat_fair, _crps_fair(xh, y[h]))
            push!(crps_log, crps(xlh, yl[h]))
            push!(crps_log_fair, _crps_fair(xlh, yl[h]))
        end
        push!(es_nat, es(X, y))
        push!(es_nat_fair, _es_fair(X, y))
        push!(es_log, es(Xl, yl))
        push!(es_log_fair, _es_fair(Xl, yl))
        push!(vs_nat, vs(X, y; p = 0.5))
        push!(vs_log, vs(Xl, yl; p = 0.5))
        cs_x = vec(sum(X; dims = 1))
        cs_y = sum(y)
        push!(cum_nat, crps(cs_x, cs_y))
        push!(cum_nat_fair, _crps_fair(cs_x, cs_y))
        cs_xl = log1p.(cs_x)
        cs_yl = log1p(cs_y)
        push!(cum_log, crps(cs_xl, cs_yl))
        push!(cum_log_fair, _crps_fair(cs_xl, cs_yl))
    end
    return (
        marginal_crps_nat_edf = mean(crps_nat),
        marginal_crps_nat_fair = mean(crps_nat_fair),
        marginal_crps_log1p_edf = mean(crps_log),
        marginal_crps_log1p_fair = mean(crps_log_fair),
        es_nat_edf = mean(es_nat),
        es_nat_fair = mean(es_nat_fair),
        es_log1p_edf = mean(es_log),
        es_log1p_fair = mean(es_log_fair),
        vs_nat_p05 = mean(vs_nat),
        vs_log1p_p05 = mean(vs_log),
        cum_crps_nat_edf = mean(cum_nat),
        cum_crps_nat_fair = mean(cum_nat_fair),
        cum_crps_log1p_edf = mean(cum_log),
        cum_crps_log1p_fair = mean(cum_log_fair),
        buggy_log_of_mean_crps = log(mean(crps_nat)),
        buggy_mean_of_log_crps = mean(log.(crps_nat)),
    )
end

function _relative_summary(
        sc_map::AbstractDict,
        mname::AbstractString,
        bname::AbstractString,
        ids::AbstractVector{<:Integer},
    )
    ms = Float64[sc_map[mname][i] for i in ids]
    bs = Float64[sc_map[bname][i] for i in ids]
    ratios = ms ./ bs
    return (
        n_matched = length(ids),
        mean_score = mean(ms),
        mean_baseline_matched = mean(bs),
        collective_rel_score = mean(ms) / mean(bs),
        buggy_arith_mean_of_ratios = mean(ratios),
        buggy_geom_mean_of_ratios = exp(mean(log.(ratios))),
    )
end

struct _E3Cell
    y_mat::Float64
    y_asof::Float64
    samps::Vector{Float64}
    leaked::Bool
end

function _czado_pit_bins(
        rows::AbstractVector{_E3Cell}, use_matured::Bool; nbins::Integer = 10
    )::Vector{Float64}
    n = Int(nbins)
    edges = collect(range(0.0, 1.0; length = n + 1))
    cdf_vals = Float64[
        mean(
            _czado_pit_cdf(
                r.samps, use_matured ? r.y_mat : r.y_asof, u
            ) for r in rows
        )
            for u in edges
    ]
    bins = Float64[cdf_vals[b + 1] - cdf_vals[b] for b in 1:n]
    isapprox(sum(bins), 1.0; atol = 1.0e-12) || error(
        "Czado PIT bins must sum to 1, got $(sum(bins))"
    )
    return bins
end

function _summarise_e3(rows::AbstractVector{_E3Cell}, use_matured::Bool)
    crps_v = Float64[]
    crps_fair_v = Float64[]
    crps_log_v = Float64[]
    crps_log_fair_v = Float64[]
    cov50 = Float64[]
    cov90 = Float64[]
    biases = Float64[]
    maes = Float64[]
    leaked_n = count(r -> r.leaked, rows)
    for r in rows
        y = use_matured ? r.y_mat : r.y_asof
        s = r.samps
        sl = log1p.(s)
        yl = log1p(y)
        push!(crps_v, crps(s, y))
        push!(crps_fair_v, _crps_fair(s, y))
        push!(crps_log_v, crps(sl, yl))
        push!(crps_log_fair_v, _crps_fair(sl, yl))
        q05 = quantile(s, 0.05)
        q25 = quantile(s, 0.25)
        q50 = quantile(s, 0.5)
        q75 = quantile(s, 0.75)
        q95 = quantile(s, 0.95)
        push!(cov50, (q25 <= y <= q75) ? 1.0 : 0.0)
        push!(cov90, (q05 <= y <= q95) ? 1.0 : 0.0)
        push!(biases, _discrete_bias(s, y))
        push!(maes, abs(q50 - y))
    end
    pit_bins = _czado_pit_bins(rows, use_matured; nbins = 10)
    return (
        n_cells = length(rows),
        n_leaked_vintage = leaked_n,
        crps_edf = mean(crps_v),
        crps_fair = mean(crps_fair_v),
        crps_log1p_edf = mean(crps_log_v),
        crps_log1p_fair = mean(crps_log_fair_v),
        mae_median = mean(maes),
        coverage_50_type7 = mean(cov50),
        coverage_90_type7 = mean(cov90),
        bias_mean = mean(biases),
        czado_pit_decile_bins = pit_bins,
        czado_pit_outer_mass = pit_bins[1] + pit_bins[10],
    )
end

function _q_from_norm(
        mu::Real,
        sd::Real,
        q_levels::AbstractVector{<:Real}
    )::Vector{Float64}
    d = Normal(Float64(mu), Float64(sd))
    vals = Float64[
        max(0.0, round(quantile(d, p); digits = 2)) for p in q_levels
    ]
    sort!(vals)
    return vals
end

struct _E4Task
    y::Vector{Float64}
    forecasts::Dict{String, Matrix{Float64}}
end

const _E4_MODELS = (
    "true_P",
    "shifted",
    "underdispersed",
    "overdispersed",
    "point_median",
    "corr_broken",
)

function _draw_ar1_normal(
        rng::AbstractRNG, h::Integer, mu::Real, sd::Real, rho::Real
    )::Vector{Float64}
    h_int = Int(h)
    mu_f = Float64(mu)
    sd_f = Float64(sd)
    rho_f = Float64(rho)
    z = Vector{Float64}(undef, h_int)
    innov_sd = sqrt(1.0 - rho_f^2)
    z[1] = inv_randn(rng)
    for j in 2:h_int
        z[j] = rho_f * z[j - 1] + innov_sd * inv_randn(rng)
    end
    return Float64[round(mu_f + sd_f * z[j]; digits = 3) for j in 1:h_int]
end

function _summarise_e4(
        tasks::AbstractVector{_E4Task},
        mname::AbstractString,
        q_levels::AbstractVector{<:Real},
    )
    crps_edf_v = Float64[]
    crps_fair_v = Float64[]
    wis_v = Float64[]
    es_edf_v = Float64[]
    es_fair_v = Float64[]
    vs_v = Float64[]
    mae_v = Float64[]
    draw_mae_v = Float64[]
    cov90_v = Float64[]
    for t in tasks
        X = t.forecasts[String(mname)]
        y = t.y
        for h in 1:size(X, 1)
            xh = vec(X[h, :])
            yh = y[h]
            push!(crps_edf_v, crps(xh, yh))
            push!(crps_fair_v, _crps_fair(xh, yh))
            qh = Float64[quantile(xh, p) for p in q_levels]
            push!(wis_v, _wis_from_quantiles(q_levels, qh, yh))
            push!(mae_v, abs(qh[3] - yh))
            push!(draw_mae_v, mean(abs(x - yh) for x in xh))
            push!(cov90_v, (qh[1] <= yh <= qh[5]) ? 1.0 : 0.0)
        end
        push!(es_edf_v, es(X, y))
        push!(es_fair_v, _es_fair(X, y))
        push!(vs_v, vs(X, y; p = 0.5))
    end
    return (
        crps_edf = mean(crps_edf_v),
        crps_fair = mean(crps_fair_v),
        wis_q5 = mean(wis_v),
        es_edf = mean(es_edf_v),
        es_fair = mean(es_fair_v),
        vs_p05 = mean(vs_v),
        mae_median = mean(mae_v),
        mean_draw_mae = mean(draw_mae_v),
        coverage_90_type7 = mean(cov90_v),
    )
end

@doc raw"""
    generate(dir::AbstractString; seed_salt::Integer = 0) -> Vector{String}

Generate the deterministic static `forecast-evaluation` fixtures (`E0`–`E4`)
using `ScoringRules.jl` into `dir/data/` and `dir/reference/`, and update
`dir/SHA256SUMS`.

# Arguments
- `dir::AbstractString`: Target fixtures directory (typically
  `skills/forecast-evaluation/assets/fixtures`).
- `seed_salt::Integer = 0`: Optional integer offset added to scenario RNG seeds
  for release seed rotation.

# Returns
- `Vector{String}`: Written fixture paths with `SHA256SUMS` last.

# Examples
```jldoctest
julia> using EpiAwareSkills

julia> mktempdir() do dir
           files = EpiAwareSkills.ForecastEvaluationFixtures.generate(dir)
           endswith(last(files), "SHA256SUMS")
       end
true
```
"""
function generate(dir::AbstractString; seed_salt::Integer = 0)::Vector{String}
    salt = Int(seed_salt)
    data_dir = joinpath(dir, "data")
    t1_dir = joinpath(dir, "reference", "tier1")
    t2_dir = joinpath(dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(t1_dir)
    mkpath(t2_dir)
    written = String[]

    # E0: Tier 1 deterministic 4x5 trajectory matrix at 3 observation vectors.
    X_unit = Float64[
        10.0 14.0 18.0 22.0 26.0;
        12.0 17.0 23.0 29.0 35.0;
        15.0 22.0 30.0 38.0 46.0;
        18.0 27.0 37.0 47.0 57.0
    ]
    y_unit_a = Float64[17.0, 22.0, 29.0, 36.0]
    y_unit_b = Float64[25.0, 15.0, 42.0, 20.0]
    y_unit_c = Float64[11.0, 13.0, 16.0, 19.0]

    e0_rows = [Any[h, s, X_unit[h, s]] for h in 1:4 for s in 1:5]
    push!(
        written,
        write_csv(
            joinpath(data_dir, "E0_unit_kernel.csv"),
            ["horizon", "sample_id", "prediction"],
            permutedims(reduce(hcat, e0_rows)),
        ),
    )

    t1_unit = (
        fixture_schema_version = FIXTURE_SCHEMA_VERSION,
        fixture_id = "E0_unit_kernel",
        description = "Deterministic 4x5 trajectory matrix scored at 3 " *
            "observation vectors (EDF and fair values for CRPS/ES; VS and " *
            "WIS have no EDF/fair distinction).",
        tolerances = (atol = 1.0e-6, rtol = 1.0e-6),
        cases = (
            y_a = _score_unit(X_unit, y_unit_a),
            y_b = _score_unit(X_unit, y_unit_b),
            y_c = _score_unit(X_unit, y_unit_c),
        ),
    )
    push!(written, save_json(joinpath(t1_dir, "E0_unit_kernel.json"), t1_unit))

    # E1: Correlated vs independent trajectories and natural vs log1p scale
    # contrast.
    rng1 = MersenneTwister(20260120 + salt)
    k1 = 20
    h1 = 4
    m1 = 30
    e1_tasks = _E1Task[]
    e1_obs_rows = Vector{Any}[]
    e1_fc_rows = Vector{Any}[]

    for k in 1:k1
        is_small = k <= 10
        regime = is_small ? "low_origin_count" : "high_origin_count"
        loc = is_small ? "small_$k" : "large_$(k - 10)"
        base_log = is_small ? log(7.0 + k) : log(420.0 + 30.0 * (k - 10))
        drift = is_small ? 0.42 : 0.02

        z_true = zeros(Float64, h1)
        eps0 = inv_randn(rng1) * 0.36
        for h in 1:h1
            prev = h == 1 ? eps0 : z_true[h - 1]
            z_true[h] = 0.96 * prev + sqrt(
                1.0 - 0.96^2
            ) * 0.36 * inv_randn(rng1)
        end
        mu_log = Float64[base_log + drift * h for h in 1:h1]
        y_int = Int[
            round(Int, max(0.0, exp(mu_log[h] + z_true[h]) - 1.0))
                for h in 1:h1
        ]
        y_vec = Float64.(y_int)
        for h in 1:h1
            push!(e1_obs_rows, Any[k, loc, regime, h, y_int[h]])
        end

        X_joint = zeros(Float64, h1, m1)
        for m in 1:m1
            z = zeros(Float64, h1)
            e0 = inv_randn(rng1) * 0.36
            for h in 1:h1
                prev = h == 1 ? e0 : z[h - 1]
                z[h] = 0.96 * prev + sqrt(1.0 - 0.96^2) * 0.36 * inv_randn(rng1)
                X_joint[h, m] = round(
                    max(0.0, exp(mu_log[h] + z[h]) - 1.0);
                    digits = 2
                )
            end
        end

        X_indep = copy(X_joint)
        for h in 1:h1
            X_indep[h, :] = X_joint[h, inv_perm(rng1, m1)]
        end

        X_large = zeros(Float64, h1, m1)
        for m in 1:m1
            z = zeros(Float64, h1)
            e0 = inv_randn(rng1) * 0.18
            for h in 1:h1
                prev = h == 1 ? e0 : z[h - 1]
                z[h] = 0.9 * prev + sqrt(1.0 - 0.9^2) * 0.2 * inv_randn(rng1)
                center = if is_small
                    mu_log[h] - 0.38 * h
                else
                    0.45 * log1p(y_vec[h]) + 0.55 * mu_log[h]
                end
                X_large[h, m] = round(
                    max(0.0, exp(center + z[h]) - 1.0);
                    digits = 2
                )
            end
        end

        push!(e1_tasks, _E1Task(regime, y_vec, X_joint, X_indep, X_large))
        for (mname, X) in (
                ("joint", X_joint),
                ("indep", X_indep),
                ("large_tuned", X_large),
            )
            for h in 1:h1, s in 1:m1
                push!(e1_fc_rows, Any[k, h, mname, s, X[h, s]])
            end
        end
    end

    push!(
        written,
        write_csv(
            joinpath(data_dir, "E1_observations.csv"),
            ["task_id", "location", "origin_regime", "horizon", "observed"],
            permutedims(reduce(hcat, e1_obs_rows)),
        ),
    )
    push!(
        written,
        write_csv(
            joinpath(data_dir, "E1_forecasts.csv"),
            ["task_id", "horizon", "model", "sample_id", "prediction"],
            permutedims(reduce(hcat, e1_fc_rows)),
        ),
    )

    e1_m = (
        joint = _summarise_e1(e1_tasks, :joint),
        indep = _summarise_e1(e1_tasks, :indep),
        large_tuned = _summarise_e1(e1_tasks, :large_tuned),
    )
    e1_ref = (
        fixture_schema_version = FIXTURE_SCHEMA_VERSION,
        fixture_id = "E1_correlated_trajectories_and_scale",
        tolerances = (atol = 1.0e-4, rtol = 1.0e-4),
        invariants = (
            marginal_crps_tie = "joint == indep within 1e-10 on both scales",
            multivariate_separation = "joint < indep on es, vs, and cum_crps " *
                "on both scales",
            scale_ranking_reversal = "large_tuned < joint on natural scale, " *
                "joint < large_tuned on log1p scale",
        ),
        models = e1_m,
    )
    push!(
        written,
        save_json(
            joinpath(t2_dir, "E1_correlated_trajectories_and_scale.json"),
            e1_ref,
        ),
    )

    # E2: Collective relative scores (Pohle et al. arXiv:2612.07524) and
    # missingness.
    rng2 = MersenneTwister(20260202 + salt)
    n2 = 40
    q_levels = Float64[0.05, 0.25, 0.5, 0.75, 0.95]
    e2_scores = Dict{String, Dict{Int, Float64}}(
        "baseline" => Dict{Int, Float64}(),
        "model_better" => Dict{Int, Float64}(),
        "model_partial" => Dict{Int, Float64}(),
    )
    e2_scores_log = Dict{String, Dict{Int, Float64}}(
        "baseline" => Dict{Int, Float64}(),
        "model_better" => Dict{Int, Float64}(),
        "model_partial" => Dict{Int, Float64}(),
    )
    e2_regime = Dict{Int, String}()
    e2_obs_rows = Vector{Any}[]
    e2_fc_rows = Vector{Any}[]

    for i in 1:n2
        is_low = i <= 20
        regime = is_low ? "low_origin_activity" : "high_origin_activity"
        loc = isodd(i) ? "loc_A" : "loc_B"
        h = mod1(i, 4)
        origin = _iso_date(1 + 7 * ((i - 1) ÷ 4))
        e2_regime[i] = regime

        if is_low
            y = max(3, round(Int, 10.0 + 4.0 * inv_randn(rng2)))
            q_base = _q_from_norm(y + 0.15 * inv_randn(rng2), 0.7, q_levels)
            q_better = _q_from_norm(y + 1.1 * inv_randn(rng2), 2.2, q_levels)
            q_partial = _q_from_norm(y + 0.9 * inv_randn(rng2), 1.6, q_levels)
        else
            y = max(60, round(Int, 150.0 + 35.0 * inv_randn(rng2)))
            q_base = _q_from_norm(
                y - 28.0 + 10.0 * inv_randn(rng2),
                18.0,
                q_levels
            )
            q_better = _q_from_norm(
                y - 3.0 + 8.0 * inv_randn(rng2),
                16.0,
                q_levels
            )
            q_partial = nothing
        end

        push!(e2_obs_rows, Any[i, origin, loc, regime, h, y])
        yf = Float64(y)
        for (mname, qv) in (
                ("baseline", q_base),
                ("model_better", q_better),
                ("model_partial", q_partial),
            )
            qv === nothing && continue
            push!(
                e2_fc_rows,
                Any[
                    i, origin, loc, regime, h, mname,
                    qv[1], qv[2], qv[3], qv[4], qv[5],
                ],
            )
            e2_scores[mname][i] = _wis_from_quantiles(q_levels, qv, yf)
            e2_scores_log[mname][i] = _wis_from_quantiles(
                q_levels, log1p.(qv), log1p(yf)
            )
        end
    end

    push!(
        written,
        write_csv(
            joinpath(data_dir, "E2_observations.csv"),
            [
                "target_id", "origin_date", "location", "origin_regime",
                "horizon", "observed",
            ],
            permutedims(reduce(hcat, e2_obs_rows)),
        ),
    )
    push!(
        written,
        write_csv(
            joinpath(data_dir, "E2_forecasts.csv"),
            [
                "target_id", "origin_date", "location", "origin_regime",
                "horizon", "model", "q05", "q25", "q50", "q75", "q95",
            ],
            permutedims(reduce(hcat, e2_fc_rows)),
        ),
    )

    ids_all = sort(collect(keys(e2_scores["baseline"])))
    ids_low = Int[i for i in ids_all if e2_regime[i] == "low_origin_activity"]
    ids_high = Int[i for i in ids_all if e2_regime[i] == "high_origin_activity"]
    ids_partial = sort(collect(keys(e2_scores["model_partial"])))

    e2_ref = (
        fixture_schema_version = FIXTURE_SCHEMA_VERSION,
        fixture_id = "E2_relative_scores_and_missingness",
        tolerances = (atol = 1.0e-4, rtol = 1.0e-4),
        invariants = (
            baseline_self_ratio = "baseline vs baseline collective_rel_score " *
                "== 1.0",
            collective_beats_baseline = "model_better collective_rel_score < " *
                "1 while buggy pointwise ratios > 1 (Pohle et al. " *
                "arXiv:2612.07524)",
            matched_missingness = "model_partial matched " *
                "collective_rel_score > 1 (n=20/40) while buggy unmatched " *
                "ratio < 0.2",
        ),
        model_better_all_nat = _relative_summary(
            e2_scores, "model_better", "baseline", ids_all
        ),
        model_better_low_origin_nat = _relative_summary(
            e2_scores, "model_better", "baseline", ids_low
        ),
        model_better_high_origin_nat = _relative_summary(
            e2_scores, "model_better", "baseline", ids_high
        ),
        model_better_all_log1p = _relative_summary(
            e2_scores_log, "model_better", "baseline", ids_all
        ),
        model_partial_matched_nat = _relative_summary(
            e2_scores, "model_partial", "baseline", ids_partial
        ),
        model_partial_buggy_unmatched_ratio_nat = mean(
            values(e2_scores["model_partial"])
        ) /
            mean(values(e2_scores["baseline"])),
    )
    push!(
        written,
        save_json(
            joinpath(t2_dir, "E2_relative_scores_and_missingness.json"),
            e2_ref,
        ),
    )

    # E3: Calibration (coverage, Funk bias, Czado non-randomised PIT) and
    # vintage discipline.
    rng3 = MersenneTwister(20260322 + salt)
    m3 = 40
    completeness_curve = (0.22, 0.4, 0.56, 0.7, 0.81, 0.89, 0.94, 0.98)
    e3_data = Dict{String, Vector{_E3Cell}}(
        "calibrated" => _E3Cell[],
        "overconfident" => _E3Cell[],
        "unadjusted" => _E3Cell[],
        "leaked" => _E3Cell[],
    )
    e3_obs_rows = Vector{Any}[]
    e3_vin_rows = Vector{Any}[]
    e3_fc_rows = Vector{Any}[]

    tid = 0
    for o in 1:8
        origin_doy = 32 + 7 * (o - 1) # 2026-02-01 + 7*(o-1)
        origin_str = _iso_date(origin_doy)
        leaked_str = _iso_date(origin_doy + 28)
        for h in -7:0
            tid += 1
            ref_str = _iso_date(origin_doy + h)
            age = -h
            comp = completeness_curve[age + 1]
            mu_true = 80.0 + 18.0 * sin(0.6 * o) + 2.0 * h
            d_nb = nb2(mu_true, 12.0)
            y_mat = Int(inv_draw(rng3, d_nb))
            y_asof = Int(inv_draw(rng3, Binomial(y_mat, comp)))
            is_complete = age >= 7 ? 1 : 0
            push!(
                e3_obs_rows,
                Any[tid, origin_str, ref_str, h, y_asof, y_mat, is_complete],
            )

            s_cal = Float64[Float64(inv_draw(rng3, d_nb)) for _ in 1:m3]
            mu_hat = mean(s_cal)
            s_over = Float64[
                max(0.0, round(mu_hat + (x - mu_hat) / 4.0)) for x in s_cal
            ]
            mu_inc = mu_true * comp
            d_unadj = nb2(max(1.0, mu_inc), 12.0)
            s_unadj = Float64[Float64(inv_draw(rng3, d_unadj)) for _ in 1:m3]
            s_leak = Float64[
                max(0.0, round(y_mat + 2.5 * inv_randn(rng3))) for _ in 1:m3
            ]

            for (mname, samps, vstr, is_leaked) in (
                    ("calibrated", s_cal, origin_str, false),
                    ("overconfident", s_over, origin_str, false),
                    ("unadjusted", s_unadj, origin_str, false),
                    ("leaked", s_leak, leaked_str, true),
                )
                push!(
                    e3_data[mname],
                    _E3Cell(Float64(y_mat), Float64(y_asof), samps, is_leaked),
                )
                push!(e3_vin_rows, Any[tid, mname, origin_str, vstr])
                for s in 1:m3
                    push!(e3_fc_rows, Any[tid, mname, s, Int(samps[s])])
                end
            end
        end
    end

    push!(
        written,
        write_csv(
            joinpath(data_dir, "E3_observations.csv"),
            [
                "target_id", "origin_date", "reference_date", "horizon",
                "observed_as_of_origin", "observed_matured",
                "is_complete_at_origin",
            ],
            permutedims(reduce(hcat, e3_obs_rows)),
        ),
    )
    push!(
        written,
        write_csv(
            joinpath(data_dir, "E3_vintages.csv"),
            ["target_id", "model", "origin_date", "data_vintage_used"],
            permutedims(reduce(hcat, e3_vin_rows)),
        ),
    )
    push!(
        written,
        write_csv(
            joinpath(data_dir, "E3_forecasts.csv"),
            ["target_id", "model", "sample_id", "prediction"],
            permutedims(reduce(hcat, e3_fc_rows)),
        ),
    )

    e3_ref = (
        fixture_schema_version = FIXTURE_SCHEMA_VERSION,
        fixture_id = "E3_calibration_and_vintage_discipline",
        tolerances = (
            score_atol = 1.0e-4,
            score_rtol = 1.0e-4,
            coverage_cell_tolerance = "3/64 (0.046875) across Hyndman-Fan " *
                "quantile types; exact at type-7",
            czado_pit_atol = 1.0e-4,
        ),
        invariants = (
            calibrated_wins_matured = "calibrated wins among valid " *
                "prospective models on matured truth with ~50%/90% coverage " *
                "and ~0.20 Czado outer PIT mass",
            overconfident_caught = "overconfident has lower MAE but <25% " *
                "50%-coverage, <55% 90%-coverage, and U-shaped Czado PIT " *
                "outer mass >0.65",
            vintage_trap = "scoring against observed_as_of_origin falsely " *
                "ranks unadjusted above calibrated",
            lookahead_rejected = "leaked violates data_vintage_used <= " *
                "origin_date on all 64 rows (metadata discipline check; real " *
                "leakage is unlabelled)",
        ),
        matured_truth = (
            calibrated = _summarise_e3(e3_data["calibrated"], true),
            overconfident = _summarise_e3(e3_data["overconfident"], true),
            unadjusted = _summarise_e3(e3_data["unadjusted"], true),
            leaked_must_reject = _summarise_e3(e3_data["leaked"], true),
        ),
        buggy_incomplete_origin_truth = (
            calibrated = _summarise_e3(e3_data["calibrated"], false),
            unadjusted = _summarise_e3(e3_data["unadjusted"], false),
        ),
    )
    push!(
        written,
        save_json(
            joinpath(t2_dir, "E3_calibration_and_vintage_discipline.json"),
            e3_ref,
        ),
    )

    # E4: Proper scoring rule propriety and improper-metric negative controls.
    # Uses inverse-CDF sampling on MersenneTwister Float64 uniforms only, so
    # generated bytes are identical across Julia 1.12 and Julia 1.13.
    rng4 = MersenneTwister(20260409 + salt)
    k4 = 28
    h4 = 3
    m4 = 30
    mu4 = 10.0
    sd4 = 2.0
    rho4 = 0.88
    shift4 = (-1.0, 0.8, 2.6)
    e4_tasks = _E4Task[]
    e4_obs_rows = Vector{Any}[]
    e4_fc_rows = Vector{Any}[]

    for k in 1:k4
        y_vec = _draw_ar1_normal(rng4, h4, mu4, sd4, rho4)
        for h in 1:h4
            push!(e4_obs_rows, Any[k, h, y_vec[h]])
        end

        X_true = Matrix{Float64}(undef, h4, m4)
        for s in 1:m4
            X_true[:, s] = _draw_ar1_normal(rng4, h4, mu4, sd4, rho4)
        end
        X_shifted = Float64[
            round(X_true[h, s] + shift4[h]; digits = 3) for h in 1:h4, s in 1:m4
        ]
        X_under = Float64[
            round(
                mu4 + 0.35 * (X_true[h, s] - mu4);
                digits = 3
            ) for h in 1:h4, s in 1:m4
        ]
        X_over = Float64[
            round(
                mu4 + 2.2 * (X_true[h, s] - mu4);
                digits = 3
            ) for h in 1:h4, s in 1:m4
        ]
        X_median = fill(mu4, h4, m4)
        X_corr_broken = Float64[
            X_true[h, mod1(s + 11 * (h - 1), m4)] for h in 1:h4, s in 1:m4
        ]

        fc_map = Dict{String, Matrix{Float64}}(
            "true_P" => X_true,
            "shifted" => X_shifted,
            "underdispersed" => X_under,
            "overdispersed" => X_over,
            "point_median" => X_median,
            "corr_broken" => X_corr_broken,
        )
        push!(e4_tasks, _E4Task(y_vec, fc_map))
        for mname in _E4_MODELS
            Xm = fc_map[mname]
            for h in 1:h4, s in 1:m4
                push!(e4_fc_rows, Any[k, h, mname, s, Xm[h, s]])
            end
        end
    end

    push!(
        written,
        write_csv(
            joinpath(data_dir, "E4_observations.csv"),
            ["task_id", "horizon", "observed"],
            permutedims(reduce(hcat, e4_obs_rows)),
        ),
    )
    push!(
        written,
        write_csv(
            joinpath(data_dir, "E4_forecasts.csv"),
            ["task_id", "horizon", "model", "sample_id", "prediction"],
            permutedims(reduce(hcat, e4_fc_rows)),
        ),
    )

    e4_models = (
        true_P = _summarise_e4(e4_tasks, "true_P", q_levels),
        shifted = _summarise_e4(e4_tasks, "shifted", q_levels),
        underdispersed = _summarise_e4(e4_tasks, "underdispersed", q_levels),
        overdispersed = _summarise_e4(e4_tasks, "overdispersed", q_levels),
        point_median = _summarise_e4(e4_tasks, "point_median", q_levels),
        corr_broken = _summarise_e4(e4_tasks, "corr_broken", q_levels),
    )
    e4_ref = (
        fixture_schema_version = FIXTURE_SCHEMA_VERSION,
        fixture_id = "E4_propriety",
        tolerances = (atol = 1.0e-4, rtol = 1.0e-4),
        invariants = (
            univariate_propriety = "true_P strictly beats shifted, " *
                "underdispersed, overdispersed, and point_median on " *
                "crps_edf, crps_fair, and wis_q5 while tying corr_broken " *
                "within 1e-10",
            multivariate_propriety = "true_P strictly beats all five " *
                "competitors including corr_broken on es_edf, es_fair, and " *
                "vs_p05",
            improper_mae_trap = "point_median beats true_P on mean_draw_mae " *
                "(CRPS without spread) by > 15% and avoids mae_median " *
                "penalty despite collapsing coverage_90_type7 to 0",
            improper_coverage_trap = "overdispersed beats true_P on " *
                "coverage_90_type7 (> 0.96) despite severe sharpness penalty",
        ),
        models = e4_models,
    )
    push!(
        written,
        save_json(
            joinpath(t2_dir, "E4_propriety.json"),
            e4_ref,
        ),
    )

    manifest = (
        fixture_schema_version = FIXTURE_SCHEMA_VERSION,
        suite = "forecast-evaluation",
        version = "0.1.0",
        fixtures = [
            (
                id = "E0",
                files = ["E0_unit_kernel.csv"],
                tier = "tier1",
                description = "Deterministic 4x5 trajectory ensemble; " *
                    "evaluate scoring rules at y_a, y_b, y_c from " *
                    "reference/tier1/E0_unit_kernel.json.",
            ),
            (
                id = "E1",
                files = ["E1_observations.csv", "E1_forecasts.csv"],
                tier = "tier2",
                n_tasks = k1,
                horizons = h1,
                n_samples = m1,
                models = ["joint", "indep", "large_tuned"],
                scales = ["natural", "log1p"],
            ),
            (
                id = "E2",
                files = ["E2_observations.csv", "E2_forecasts.csv"],
                tier = "tier2",
                n_targets = n2,
                quantile_levels = q_levels,
                baseline = "baseline",
                models = ["baseline", "model_better", "model_partial"],
            ),
            (
                id = "E3",
                files = [
                    "E3_observations.csv", "E3_vintages.csv",
                    "E3_forecasts.csv",
                ],
                tier = "tier2",
                n_cells = 64,
                n_samples = m3,
                models = [
                    "calibrated", "overconfident", "unadjusted", "leaked",
                ],
                vintage_rule = "data_vintage_used <= origin_date",
            ),
            (
                id = "E4",
                files = ["E4_observations.csv", "E4_forecasts.csv"],
                tier = "tier2",
                n_tasks = k4,
                horizons = h4,
                n_samples = m4,
                quantile_levels = q_levels,
                models = collect(_E4_MODELS),
            ),
        ],
    )
    push!(written, save_json(joinpath(data_dir, "manifest.json"), manifest))
    push!(written, write_sha256sums(dir))
    return written
end

end # module ForecastEvaluationFixtures
