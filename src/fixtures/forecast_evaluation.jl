"""
    ForecastEvaluationFixtures

Internal fixture generator module for the `forecast-evaluation` skill.
"""
module ForecastEvaluationFixtures

    using ..EpiAwareSkills: write_sha256sums
    using Distributions: Binomial, NegativeBinomial, Normal, quantile
    using LinearAlgebra: norm
    using Printf: @sprintf
    using Random: MersenneTwister, randperm
    using ScoringRules: crps, es, interval_score, quantile_score, vs
    using Statistics: mean

    function _fe_crps_fair(dat::AbstractVector{Float64}, y::Float64)::Float64
        m = length(dat)
        t1 = mean(abs(x - y) for x in dat)
        s2 = 0.0
        @inbounds for i in 1:m, j in (i + 1):m
            s2 += 2.0 * abs(dat[i] - dat[j])
        end
        return t1 - s2 / (2.0 * m * (m - 1))
    end

    function _fe_es_fair(X::Matrix{Float64}, y::Vector{Float64})::Float64
        m = size(X, 2)
        t1 = mean(norm(view(X, :, i) .- y) for i in 1:m)
        s2 = 0.0
        @inbounds for i in 1:m, j in (i + 1):m
            s2 += 2.0 * norm(view(X, :, i) .- view(X, :, j))
        end
        return t1 - s2 / (2.0 * m * (m - 1))
    end

    function _fe_wis_from_quantiles(
            q_levels::Vector{Float64}, q_vals::Vector{Float64}, y::Float64
        )::Float64
        k_int = (length(q_levels) - 1) ÷ 2
        w_pinball = quantile_score(q_levels, q_vals, y; reduce = sum) / (k_int + 0.5)
        if length(q_levels) == 5 &&
                q_levels[1] == 0.05 &&
                q_levels[2] == 0.25 &&
                q_levels[3] == 0.5 &&
                q_levels[4] == 0.75 &&
                q_levels[5] == 0.95
            w_is = (
                0.5 * abs(y - q_vals[3]) +
                    0.25 * interval_score(q_vals[2], q_vals[4], y, 0.5) +
                    0.05 * interval_score(q_vals[1], q_vals[5], y, 0.9)
            ) / 2.5
            isapprox(w_pinball, w_is; atol = 1.0e-12) || error(
                "WIS pinball/interval_score mismatch: $w_pinball vs $w_is"
            )
        end
        return w_pinball
    end

    function _fe_discrete_bias(dat::Vector{Float64}, y::Float64)::Float64
        return 1.0 - (mean(x <= y for x in dat) + mean(x <= y - 1.0 for x in dat))
    end

    function _fe_czado_pit_cdf(dat::Vector{Float64}, y::Float64, u::Float64)::Float64
        u <= 0.0 && return 0.0
        u >= 1.0 && return 1.0
        px = mean(x <= y for x in dat)
        pxm1 = mean(x <= y - 1.0 for x in dat)
        if u <= pxm1
            return 0.0
        elseif u >= px
            return 1.0
        else
            return (u - pxm1) / (px - pxm1)
        end
    end

    function _fe_iso_date_2026(day_of_year::Int)::String
        month_days = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
        d = day_of_year
        m = 1
        while m <= 12 && d > month_days[m]
            d -= month_days[m]
            m += 1
        end
        return @sprintf("2026-%02d-%02d", m, d)
    end

    function _fe_all_simple(x::AbstractVector)::Bool
        for v in x
            (v isa Number || v isa AbstractString || v isa Bool) || return false
        end
        return true
    end

    function _fe_to_json(x, indent::Int = 0)::String
        pad = " "^indent
        pad2 = " "^(indent + 2)
        if x === nothing
            return "null"
        elseif x isa Bool
            return x ? "true" : "false"
        elseif x isa Integer
            return string(x)
        elseif x isa AbstractFloat
            isfinite(x) || error("Non-finite float in JSON: $x")
            return string(round(Float64(x); sigdigits = 12))
        elseif x isa AbstractString || x isa Symbol
            s = replace(string(x), "\\" => "\\\\", "\"" => "\\\"", "\n" => "\\n")
            return "\"$s\""
        elseif x isa AbstractVector
            isempty(x) && return "[]"
            if _fe_all_simple(x) && length(x) <= 10
                return "[" * join(String[_fe_to_json(v, 0) for v in x], ", ") * "]"
            end
            items = String[pad2 * _fe_to_json(v, indent + 2) for v in x]
            return "[\n" * join(items, ",\n") * "\n" * pad * "]"
        elseif x isa NamedTuple
            ks = keys(x)
            isempty(ks) && return "{}"
            lines = String[
                pad2 * _fe_to_json(string(k), 0) * ": " *
                    _fe_to_json(getproperty(x, k), indent + 2)
                    for k in ks
            ]
            return "{\n" * join(lines, ",\n") * "\n" * pad * "}"
        else
            error("Unsupported JSON type: $(typeof(x))")
        end
    end

    function _fe_score_unit(X::Matrix{Float64}, y::Vector{Float64})
        Xl = log1p.(X)
        yl = log1p.(y)
        q_levels = Float64[0.05, 0.25, 0.5, 0.75, 0.95]
        q_h1 = Float64[quantile(vec(X[1, :]), p) for p in q_levels]
        cs_x = vec(sum(X; dims = 1))
        return (
            obs = y,
            crps_edf_by_h = Float64[crps(vec(X[h, :]), y[h]) for h in 1:size(X, 1)],
            crps_edf_mean = mean(crps(vec(X[h, :]), y[h]) for h in 1:size(X, 1)),
            crps_fair_mean = mean(_fe_crps_fair(vec(X[h, :]), y[h]) for h in 1:size(X, 1)),
            crps_log1p_edf_mean = mean(crps(vec(Xl[h, :]), yl[h]) for h in 1:size(X, 1)),
            crps_log1p_fair_mean = mean(
                _fe_crps_fair(vec(Xl[h, :]), yl[h]) for h in 1:size(X, 1)
            ),
            es_edf = es(X, y),
            es_fair = _fe_es_fair(X, y),
            es_log1p_edf = es(Xl, yl),
            es_log1p_fair = _fe_es_fair(Xl, yl),
            vs_p05 = vs(X, y; p = 0.5),
            vs_log1p_p05 = vs(Xl, yl; p = 0.5),
            cum_crps_edf = crps(cs_x, sum(y)),
            cum_crps_fair = _fe_crps_fair(cs_x, sum(y)),
            wis_q5_h1 = _fe_wis_from_quantiles(q_levels, q_h1, y[1]),
        )
    end

    struct _FE1Task
        regime::String
        y::Vector{Float64}
        joint::Matrix{Float64}
        indep::Matrix{Float64}
        large_tuned::Matrix{Float64}
    end

    function _fe_summarise_e1(tasks::Vector{_FE1Task}, field::Symbol)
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
                push!(crps_nat_fair, _fe_crps_fair(xh, y[h]))
                push!(crps_log, crps(xlh, yl[h]))
                push!(crps_log_fair, _fe_crps_fair(xlh, yl[h]))
            end
            push!(es_nat, es(X, y))
            push!(es_nat_fair, _fe_es_fair(X, y))
            push!(es_log, es(Xl, yl))
            push!(es_log_fair, _fe_es_fair(Xl, yl))
            push!(vs_nat, vs(X, y; p = 0.5))
            push!(vs_log, vs(Xl, yl; p = 0.5))
            cs_x = vec(sum(X; dims = 1))
            cs_y = sum(y)
            push!(cum_nat, crps(cs_x, cs_y))
            push!(cum_nat_fair, _fe_crps_fair(cs_x, cs_y))
            cs_xl = log1p.(cs_x)
            cs_yl = log1p(cs_y)
            push!(cum_log, crps(cs_xl, cs_yl))
            push!(cum_log_fair, _fe_crps_fair(cs_xl, cs_yl))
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

    function _fe_relative_summary(
            sc_map::Dict{String, Dict{Int, Float64}},
            mname::String,
            bname::String,
            ids::Vector{Int},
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

    struct _FE3Cell
        y_mat::Float64
        y_asof::Float64
        samps::Vector{Float64}
        leaked::Bool
    end

    function _fe_czado_pit_bins(
            rows::Vector{_FE3Cell}, use_matured::Bool; nbins::Int = 10
        )::Vector{Float64}
        edges = collect(range(0.0, 1.0; length = nbins + 1))
        cdf_vals = Float64[
            mean(
                _fe_czado_pit_cdf(
                    r.samps, use_matured ? r.y_mat : r.y_asof, u
                ) for r in rows
            )
                for u in edges
        ]
        bins = Float64[cdf_vals[b + 1] - cdf_vals[b] for b in 1:nbins]
        isapprox(sum(bins), 1.0; atol = 1.0e-12) || error(
            "Czado PIT bins must sum to 1, got $(sum(bins))"
        )
        return bins
    end

    function _fe_summarise_e3(rows::Vector{_FE3Cell}, use_matured::Bool)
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
            push!(crps_fair_v, _fe_crps_fair(s, y))
            push!(crps_log_v, crps(sl, yl))
            push!(crps_log_fair_v, _fe_crps_fair(sl, yl))
            q05 = quantile(s, 0.05)
            q25 = quantile(s, 0.25)
            q50 = quantile(s, 0.5)
            q75 = quantile(s, 0.75)
            q95 = quantile(s, 0.95)
            push!(cov50, (q25 <= y <= q75) ? 1.0 : 0.0)
            push!(cov90, (q05 <= y <= q95) ? 1.0 : 0.0)
            push!(biases, _fe_discrete_bias(s, y))
            push!(maes, abs(q50 - y))
        end
        pit_bins = _fe_czado_pit_bins(rows, use_matured; nbins = 10)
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

    function _fe_q_from_norm(mu::Float64, sd::Float64, q_levels::Vector{Float64})::Vector{Float64}
        d = Normal(mu, sd)
        vals = Float64[max(0.0, round(quantile(d, p); digits = 2)) for p in q_levels]
        sort!(vals)
        return vals
    end

    function _generate(fixtures_dir::AbstractString)::String
        data_dir = joinpath(fixtures_dir, "data")
        t1_dir = joinpath(fixtures_dir, "reference", "tier1")
        t2_dir = joinpath(fixtures_dir, "reference", "tier2")
        mkpath(data_dir)
        mkpath(t1_dir)
        mkpath(t2_dir)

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

        open(joinpath(data_dir, "E0_unit_kernel.csv"), "w") do io
            println(io, "horizon,sample_id,prediction")
            for h in 1:4, s in 1:5
                println(io, "$h,$s,$(X_unit[h, s])")
            end
        end

        t1_unit = (
            fixture_id = "E0_unit_kernel",
            description = "Deterministic 4x5 trajectory matrix scored at 3 observation vectors (EDF and fair values for CRPS/ES; VS and WIS have no EDF/fair distinction).",
            tolerances = (atol = 1.0e-6, rtol = 1.0e-6),
            cases = (
                y_a = _fe_score_unit(X_unit, y_unit_a),
                y_b = _fe_score_unit(X_unit, y_unit_b),
                y_c = _fe_score_unit(X_unit, y_unit_c),
            ),
        )
        write(joinpath(t1_dir, "E0_unit_kernel.json"), _fe_to_json(t1_unit) * "\n")

        # E1: Correlated vs independent trajectories and natural vs log1p scale contrast.
        rng1 = MersenneTwister(20260120)
        k1 = 20
        h1 = 4
        m1 = 30
        e1_tasks = _FE1Task[]

        open(joinpath(data_dir, "E1_observations.csv"), "w") do obs_io
            open(joinpath(data_dir, "E1_forecasts.csv"), "w") do fc_io
                println(obs_io, "task_id,location,origin_regime,horizon,observed")
                println(fc_io, "task_id,horizon,model,sample_id,prediction")
                for k in 1:k1
                    is_small = k <= 10
                    regime = is_small ? "low_origin_count" : "high_origin_count"
                    loc = is_small ? "small_$k" : "large_$(k - 10)"
                    base_log = is_small ? log(7.0 + k) : log(420.0 + 30.0 * (k - 10))
                    drift = is_small ? 0.42 : 0.02

                    z_true = zeros(Float64, h1)
                    eps0 = randn(rng1) * 0.36
                    for h in 1:h1
                        prev = h == 1 ? eps0 : z_true[h - 1]
                        z_true[h] = 0.96 * prev + sqrt(1.0 - 0.96^2) * 0.36 * randn(rng1)
                    end
                    mu_log = Float64[base_log + drift * h for h in 1:h1]
                    y_int = Int[round(Int, max(0.0, exp(mu_log[h] + z_true[h]) - 1.0)) for h in 1:h1]
                    y_vec = Float64.(y_int)
                    for h in 1:h1
                        println(obs_io, "$k,$loc,$regime,$h,$(y_int[h])")
                    end

                    X_joint = zeros(Float64, h1, m1)
                    for m in 1:m1
                        z = zeros(Float64, h1)
                        e0 = randn(rng1) * 0.36
                        for h in 1:h1
                            prev = h == 1 ? e0 : z[h - 1]
                            z[h] = 0.96 * prev + sqrt(1.0 - 0.96^2) * 0.36 * randn(rng1)
                            X_joint[h, m] = round(max(0.0, exp(mu_log[h] + z[h]) - 1.0); digits = 2)
                        end
                    end

                    X_indep = copy(X_joint)
                    for h in 1:h1
                        X_indep[h, :] = X_joint[h, randperm(rng1, m1)]
                    end

                    X_large = zeros(Float64, h1, m1)
                    for m in 1:m1
                        z = zeros(Float64, h1)
                        e0 = randn(rng1) * 0.18
                        for h in 1:h1
                            prev = h == 1 ? e0 : z[h - 1]
                            z[h] = 0.9 * prev + sqrt(1.0 - 0.9^2) * 0.2 * randn(rng1)
                            center = if is_small
                                mu_log[h] - 0.38 * h
                            else
                                0.45 * log1p(y_vec[h]) + 0.55 * mu_log[h]
                            end
                            X_large[h, m] = round(max(0.0, exp(center + z[h]) - 1.0); digits = 2)
                        end
                    end

                    push!(e1_tasks, _FE1Task(regime, y_vec, X_joint, X_indep, X_large))
                    for (mname, X) in (
                            ("joint", X_joint),
                            ("indep", X_indep),
                            ("large_tuned", X_large),
                        )
                        for h in 1:h1, s in 1:m1
                            println(fc_io, "$k,$h,$mname,$s,$(X[h, s])")
                        end
                    end
                end
            end
        end

        e1_m = (
            joint = _fe_summarise_e1(e1_tasks, :joint),
            indep = _fe_summarise_e1(e1_tasks, :indep),
            large_tuned = _fe_summarise_e1(e1_tasks, :large_tuned),
        )
        e1_ref = (
            fixture_id = "E1_correlated_trajectories_and_scale",
            tolerances = (atol = 1.0e-4, rtol = 1.0e-4),
            invariants = (
                marginal_crps_tie = "joint == indep within 1e-10 on both scales",
                multivariate_separation = "joint < indep on es, vs, and cum_crps on both scales",
                scale_ranking_reversal = "large_tuned < joint on natural scale, joint < large_tuned on log1p scale",
            ),
            models = e1_m,
        )
        write(
            joinpath(t2_dir, "E1_correlated_trajectories_and_scale.json"),
            _fe_to_json(e1_ref) * "\n",
        )

        # E2: Collective relative scores (Pohle et al. arXiv:2612.07524) and missingness.
        rng2 = MersenneTwister(20260202)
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

        open(joinpath(data_dir, "E2_observations.csv"), "w") do obs_io
            open(joinpath(data_dir, "E2_forecasts.csv"), "w") do fc_io
                println(obs_io, "target_id,origin_date,location,origin_regime,horizon,observed")
                println(
                    fc_io,
                    "target_id,origin_date,location,origin_regime,horizon,model,q05,q25,q50,q75,q95",
                )
                for i in 1:n2
                    is_low = i <= 20
                    regime = is_low ? "low_origin_activity" : "high_origin_activity"
                    loc = isodd(i) ? "loc_A" : "loc_B"
                    h = mod1(i, 4)
                    origin = _fe_iso_date_2026(1 + 7 * ((i - 1) ÷ 4))
                    e2_regime[i] = regime

                    if is_low
                        y = max(3, round(Int, 10.0 + 4.0 * randn(rng2)))
                        q_base = _fe_q_from_norm(y + 0.15 * randn(rng2), 0.7, q_levels)
                        q_better = _fe_q_from_norm(y + 1.1 * randn(rng2), 2.2, q_levels)
                        q_partial = _fe_q_from_norm(y + 0.9 * randn(rng2), 1.6, q_levels)
                    else
                        y = max(60, round(Int, 150.0 + 35.0 * randn(rng2)))
                        q_base = _fe_q_from_norm(y - 28.0 + 10.0 * randn(rng2), 18.0, q_levels)
                        q_better = _fe_q_from_norm(y - 3.0 + 8.0 * randn(rng2), 16.0, q_levels)
                        q_partial = nothing
                    end

                    println(obs_io, "$i,$origin,$loc,$regime,$h,$y")
                    yf = Float64(y)
                    for (mname, qv) in (
                            ("baseline", q_base),
                            ("model_better", q_better),
                            ("model_partial", q_partial),
                        )
                        qv === nothing && continue
                        println(
                            fc_io,
                            "$i,$origin,$loc,$regime,$h,$mname,$(qv[1]),$(qv[2]),$(qv[3]),$(qv[4]),$(qv[5])",
                        )
                        e2_scores[mname][i] = _fe_wis_from_quantiles(q_levels, qv, yf)
                        e2_scores_log[mname][i] = _fe_wis_from_quantiles(
                            q_levels, log1p.(qv), log1p(yf)
                        )
                    end
                end
            end
        end

        ids_all = sort(collect(keys(e2_scores["baseline"])))
        ids_low = Int[i for i in ids_all if e2_regime[i] == "low_origin_activity"]
        ids_high = Int[i for i in ids_all if e2_regime[i] == "high_origin_activity"]
        ids_partial = sort(collect(keys(e2_scores["model_partial"])))

        e2_ref = (
            fixture_id = "E2_relative_scores_and_missingness",
            tolerances = (atol = 1.0e-4, rtol = 1.0e-4),
            invariants = (
                baseline_self_ratio = "baseline vs baseline collective_rel_score == 1.0",
                collective_beats_baseline = "model_better collective_rel_score < 1 while buggy pointwise ratios > 1 (Pohle et al. arXiv:2612.07524)",
                matched_missingness = "model_partial matched collective_rel_score > 1 (n=20/40) while buggy unmatched ratio < 0.2",
            ),
            model_better_all_nat = _fe_relative_summary(
                e2_scores, "model_better", "baseline", ids_all
            ),
            model_better_low_origin_nat = _fe_relative_summary(
                e2_scores, "model_better", "baseline", ids_low
            ),
            model_better_high_origin_nat = _fe_relative_summary(
                e2_scores, "model_better", "baseline", ids_high
            ),
            model_better_all_log1p = _fe_relative_summary(
                e2_scores_log, "model_better", "baseline", ids_all
            ),
            model_partial_matched_nat = _fe_relative_summary(
                e2_scores, "model_partial", "baseline", ids_partial
            ),
            model_partial_buggy_unmatched_ratio_nat = mean(values(e2_scores["model_partial"])) /
                mean(values(e2_scores["baseline"])),
        )
        write(
            joinpath(t2_dir, "E2_relative_scores_and_missingness.json"),
            _fe_to_json(e2_ref) * "\n",
        )

        # E3: Calibration (coverage, Funk bias, Czado non-randomised PIT) and vintage discipline.
        rng3 = MersenneTwister(20260322)
        m3 = 40
        completeness_curve = (0.22, 0.4, 0.56, 0.7, 0.81, 0.89, 0.94, 0.98)
        e3_data = Dict{String, Vector{_FE3Cell}}(
            "calibrated" => _FE3Cell[],
            "overconfident" => _FE3Cell[],
            "unadjusted" => _FE3Cell[],
            "leaked" => _FE3Cell[],
        )

        open(joinpath(data_dir, "E3_observations.csv"), "w") do obs_io
            open(joinpath(data_dir, "E3_vintages.csv"), "w") do vin_io
                open(joinpath(data_dir, "E3_forecasts.csv"), "w") do fc_io
                    println(
                        obs_io,
                        "target_id,origin_date,reference_date,horizon,observed_as_of_origin,observed_matured,is_complete_at_origin",
                    )
                    println(vin_io, "target_id,model,origin_date,data_vintage_used")
                    println(fc_io, "target_id,model,sample_id,prediction")
                    tid = 0
                    for o in 1:8
                        origin_doy = 32 + 7 * (o - 1) # 2026-02-01 + 7*(o-1)
                        origin_str = _fe_iso_date_2026(origin_doy)
                        leaked_str = _fe_iso_date_2026(origin_doy + 28)
                        for h in -7:0
                            tid += 1
                            ref_str = _fe_iso_date_2026(origin_doy + h)
                            age = -h
                            comp = completeness_curve[age + 1]
                            mu_true = 80.0 + 18.0 * sin(0.6 * o) + 2.0 * h
                            p_nb = 12.0 / (12.0 + mu_true)
                            y_mat = rand(rng3, NegativeBinomial(12.0, p_nb))
                            y_asof = rand(rng3, Binomial(y_mat, comp))
                            is_complete = age >= 7 ? 1 : 0
                            println(
                                obs_io,
                                "$tid,$origin_str,$ref_str,$h,$y_asof,$y_mat,$is_complete",
                            )

                            s_cal = Float64.(rand(rng3, NegativeBinomial(12.0, p_nb), m3))
                            mu_hat = mean(s_cal)
                            s_over = Float64[
                                max(0.0, round(mu_hat + (x - mu_hat) / 4.0)) for x in s_cal
                            ]
                            mu_inc = mu_true * comp
                            p_inc = 12.0 / (12.0 + max(1.0, mu_inc))
                            s_unadj = Float64.(rand(rng3, NegativeBinomial(12.0, p_inc), m3))
                            s_leak = Float64[
                                max(0.0, round(y_mat + 2.5 * randn(rng3))) for _ in 1:m3
                            ]

                            for (mname, samps, vstr, is_leaked) in (
                                    ("calibrated", s_cal, origin_str, false),
                                    ("overconfident", s_over, origin_str, false),
                                    ("unadjusted", s_unadj, origin_str, false),
                                    ("leaked", s_leak, leaked_str, true),
                                )
                                push!(
                                    e3_data[mname],
                                    _FE3Cell(Float64(y_mat), Float64(y_asof), samps, is_leaked),
                                )
                                println(vin_io, "$tid,$mname,$origin_str,$vstr")
                                for s in 1:m3
                                    println(fc_io, "$tid,$mname,$s,$(Int(samps[s]))")
                                end
                            end
                        end
                    end
                end
            end
        end

        e3_ref = (
            fixture_id = "E3_calibration_and_vintage_discipline",
            tolerances = (
                score_atol = 1.0e-4,
                score_rtol = 1.0e-4,
                coverage_cell_tolerance = "3/64 (0.046875) across Hyndman-Fan quantile types; exact at type-7",
                czado_pit_atol = 1.0e-4,
            ),
            invariants = (
                calibrated_wins_matured = "calibrated wins among valid prospective models on matured truth with ~50%/90% coverage and ~0.20 Czado outer PIT mass",
                overconfident_caught = "overconfident has lower MAE but <25% 50%-coverage, <55% 90%-coverage, and U-shaped Czado PIT outer mass >0.65",
                vintage_trap = "scoring against observed_as_of_origin falsely ranks unadjusted above calibrated",
                lookahead_rejected = "leaked violates data_vintage_used <= origin_date on all 64 rows (metadata discipline check; real leakage is unlabelled)",
            ),
            matured_truth = (
                calibrated = _fe_summarise_e3(e3_data["calibrated"], true),
                overconfident = _fe_summarise_e3(e3_data["overconfident"], true),
                unadjusted = _fe_summarise_e3(e3_data["unadjusted"], true),
                leaked_must_reject = _fe_summarise_e3(e3_data["leaked"], true),
            ),
            buggy_incomplete_origin_truth = (
                calibrated = _fe_summarise_e3(e3_data["calibrated"], false),
                unadjusted = _fe_summarise_e3(e3_data["unadjusted"], false),
            ),
        )
        write(
            joinpath(t2_dir, "E3_calibration_and_vintage_discipline.json"),
            _fe_to_json(e3_ref) * "\n",
        )

        manifest = (
            suite = "forecast-evaluation",
            version = "0.1.0",
            fixtures = [
                (
                    id = "E0",
                    files = ["E0_unit_kernel.csv"],
                    tier = "tier1",
                    description = "Deterministic 4x5 trajectory ensemble; evaluate scoring rules at y_a, y_b, y_c from reference/tier1/E0_unit_kernel.json.",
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
                    files = ["E3_observations.csv", "E3_vintages.csv", "E3_forecasts.csv"],
                    tier = "tier2",
                    n_cells = 64,
                    n_samples = m3,
                    models = ["calibrated", "overconfident", "unadjusted", "leaked"],
                    vintage_rule = "data_vintage_used <= origin_date",
                ),
            ],
        )
        write(joinpath(data_dir, "manifest.json"), _fe_to_json(manifest) * "\n")

        return write_sha256sums(fixtures_dir)
    end

end # module ForecastEvaluationFixtures

"""
    generate_forecast_evaluation_fixtures(fixtures_dir::AbstractString) -> String

Generate the deterministic static `forecast-evaluation` fixtures (`E0`–`E3`)
using `ScoringRules.jl` into `fixtures_dir/data/` and `fixtures_dir/reference/`,
and update `fixtures_dir/SHA256SUMS`.

# Arguments
- `fixtures_dir::AbstractString`: Target fixtures directory (typically
  `skills/forecast-evaluation/assets/fixtures`).

# Returns
- `String`: Path to the generated `SHA256SUMS` file.

# Examples
```julia
mktempdir() do dir
    sums = EpiAwareSkills.generate_forecast_evaluation_fixtures(dir)
    isempty(verify_sha256sums(sums))
end
```
"""
function generate_forecast_evaluation_fixtures(fixtures_dir::AbstractString)::String
    return ForecastEvaluationFixtures._generate(fixtures_dir)
end
