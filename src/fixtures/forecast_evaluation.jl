# Canonical ScoringRules.jl fixture generator and verification helpers for
# `skills/forecast-evaluation/assets/fixtures/`.

const _FE_Q_LEVELS = Float64[0.05, 0.1, 0.25, 0.5, 0.75, 0.9, 0.95]

function _round6(x::Real)::Float64
    return round(Float64(x); digits = 6)
end

function _round6_vec(xs::AbstractVector{<:Real})::Vector{Float64}
    return Float64[_round6(x) for x in xs]
end

function _fair_crps(x::AbstractVector{Float64}, y::Float64)::Float64
    m = length(x)
    m < 2 && throw(ArgumentError("fair CRPS requires at least 2 ensemble members"))
    term_xy = 0.0
    @inbounds for xi in x
        term_xy += abs(xi - y)
    end
    term_xy /= m
    pair_sum = 0.0
    @inbounds for i in 1:m
        xi = x[i]
        for j in (i + 1):m
            pair_sum += abs(xi - x[j])
        end
    end
    return term_xy - pair_sum / (m * (m - 1))
end

function _fair_es(X::AbstractMatrix{Float64}, y::AbstractVector{Float64})::Float64
    m = size(X, 2)
    m < 2 && throw(ArgumentError("fair ES requires at least 2 ensemble members"))
    term_xy = 0.0
    @inbounds for i in 1:m
        term_xy += norm(view(X, :, i) .- y)
    end
    term_xy /= m
    pair_sum = 0.0
    @inbounds for i in 1:m
        xi = view(X, :, i)
        for j in (i + 1):m
            pair_sum += norm(xi .- view(X, :, j))
        end
    end
    return term_xy - pair_sum / (m * (m - 1))
end

function _wis_from_quantiles(
        q_levels::Vector{Float64}, q_vals::Vector{Float64}, y::Float64
    )::Float64
    n = length(q_levels)
    length(q_vals) == n ||
        throw(DimensionMismatch("q_levels and q_vals must have equal length"))
    isodd(n) || throw(ArgumentError("symmetric quantile grid requires odd length"))
    mid_idx = (n + 1) ÷ 2
    abs(q_levels[mid_idx] - 0.5) < 1.0e-12 ||
        throw(ArgumentError("middle quantile must be 0.5"))
    K = mid_idx - 1
    total = 0.5 * abs(y - q_vals[mid_idx])
    for k in 1:K
        lo_p = q_levels[k]
        hi_p = q_levels[n - k + 1]
        level = hi_p - lo_p
        alpha = 1.0 - level
        total += 0.5 * alpha * interval_score(q_vals[k], q_vals[n - k + 1], y, level)
    end
    return total / (K + 0.5)
end

function _czado_pit_bins(
        samples::Vector{Vector{Float64}}, y::Vector{Float64}; nbins::Int = 10
    )::Vector{Float64}
    n = length(y)
    n == length(samples) ||
        throw(DimensionMismatch("samples and y must have equal length"))
    bins = zeros(Float64, nbins)
    @inbounds for t in 1:n
        s = samples[t]
        yt = y[t]
        m = length(s)
        c_lt = 0
        c_le = 0
        for xi in s
            c_lt += Int(xi < yt)
            c_le += Int(xi <= yt)
        end
        p_lo = c_lt / m
        p_hi = c_le / m
        if p_hi <= p_lo
            idx = clamp(floor(Int, p_hi * nbins) + 1, 1, nbins)
            bins[idx] += 1.0
        else
            width = p_hi - p_lo
            for k in 1:nbins
                u_lo = (k - 1) / nbins
                u_hi = k / nbins
                overlap = min(p_hi, u_hi) - max(p_lo, u_lo)
                if overlap > 0.0
                    bins[k] += overlap / width
                end
            end
        end
    end
    bins ./= n
    return bins
end

function _funk_bias(samples::Vector{Vector{Float64}}, y::Vector{Float64})::Float64
    n = length(y)
    n == length(samples) ||
        throw(DimensionMismatch("samples and y must have equal length"))
    total = 0.0
    @inbounds for t in 1:n
        s = samples[t]
        yt = y[t]
        m = length(s)
        c_lt = 0
        c_le = 0
        for xi in s
            c_lt += Int(xi < yt)
            c_le += Int(xi <= yt)
        end
        total += 1.0 - (c_le / m + c_lt / m)
    end
    return total / n
end

function _empirical_coverage(
        samples::Vector{Vector{Float64}}, y::Vector{Float64}, level::Float64
    )::Float64
    lo_p = 0.5 * (1.0 - level)
    hi_p = 1.0 - lo_p
    covered = 0
    for t in eachindex(y)
        lo = quantile(samples[t], lo_p)
        hi = quantile(samples[t], hi_p)
        if lo <= y[t] <= hi
            covered += 1
        end
    end
    return covered / length(y)
end

function _paired_origin_block_bootstrap(
        diffs_by_origin::Vector{Float64};
        block_len::Int = 3, n_boot::Int = 1000, seed::Int = 202605
    )
    rng = MersenneTwister(seed)
    n_origins = length(diffs_by_origin)
    n_blocks = cld(n_origins, block_len)
    boots = Vector{Float64}(undef, n_boot)
    buf = Vector{Float64}(undef, n_origins)
    for b in 1:n_boot
        pos = 1
        for _ in 1:n_blocks
            start = mod1(abs(rand(rng, Int)), n_origins)
            for offset in 0:(block_len - 1)
                pos > n_origins && break
                idx = mod1(start + offset, n_origins)
                buf[pos] = diffs_by_origin[idx]
                pos += 1
            end
        end
        boots[b] = mean(buf)
    end
    return (
        mean_diff = mean(diffs_by_origin),
        ci_lower = Float64(quantile(boots, 0.025)),
        ci_upper = Float64(quantile(boots, 0.975)),
        prob_better = mean(b < 0.0 for b in boots),
    )
end

function _write_json(path::AbstractString, data)
    open(path, "w") do io
        JSON.print(io, data, 2)
        write(io, '\n')
    end
    return path
end

function _build_e0_data()
    rng = MersenneTwister(202600)
    d = 4
    m = 20
    means = Float64[20.0, 26.0, 33.0, 40.0]
    sds = Float64[4.0, 6.0, 8.0, 10.0]
    X = Matrix{Float64}(undef, d, m)
    for h in 1:d
        for k in 1:m
            X[h, k] = Float64(max(0, round(Int, means[h] + sds[h] * randn(rng))))
        end
    end
    q_mat = Matrix{Float64}(undef, d, length(_FE_Q_LEVELS))
    for h in 1:d
        row = vec(X[h, :])
        for (qi, q) in enumerate(_FE_Q_LEVELS)
            q_mat[h, qi] = _round6(quantile(row, q))
        end
    end
    obs = Dict{String, Vector{Float64}}(
        "obs_central" => Float64[20, 25, 31, 38],
        "obs_upper_tail" => Float64[28, 39, 55, 72],
        "obs_zero_drop" => Float64[15, 10, 4, 0],
    )
    obs_order = String["obs_central", "obs_upper_tail", "obs_zero_drop"]
    return (X = X, q_mat = q_mat, obs = obs, obs_order = obs_order)
end

function _score_e0(X::Matrix{Float64}, q_mat::Matrix{Float64}, y::Vector{Float64})
    d = length(y)
    q_levels = _FE_Q_LEVELS
    X_log = log1p.(X)
    y_log = log1p.(y)
    q_log = log1p.(q_mat)
    crps_edf_nat = Float64[crps(vec(X[h, :]), y[h]; method = :edf) for h in 1:d]
    crps_fair_nat = Float64[_fair_crps(vec(X[h, :]), y[h]) for h in 1:d]
    wis_nat = Float64[
        _wis_from_quantiles(q_levels, vec(q_mat[h, :]), y[h]) for h in 1:d
    ]
    crps_edf_log = Float64[crps(vec(X_log[h, :]), y_log[h]; method = :edf) for h in 1:d]
    crps_fair_log = Float64[_fair_crps(vec(X_log[h, :]), y_log[h]) for h in 1:d]
    wis_log = Float64[
        _wis_from_quantiles(q_levels, vec(q_log[h, :]), y_log[h]) for h in 1:d
    ]
    return Dict{String, Any}(
        "natural" => Dict{String, Any}(
            "es_edf" => _round6(es(X, y)),
            "es_fair" => _round6(_fair_es(X, y)),
            "vs_p05" => _round6(vs(X, y; p = 0.5)),
            "vs_p10" => _round6(vs(X, y; p = 1.0)),
            "crps_edf" => _round6_vec(crps_edf_nat),
            "crps_fair" => _round6_vec(crps_fair_nat),
            "wis" => _round6_vec(wis_nat),
        ),
        "log1p" => Dict{String, Any}(
            "es_edf" => _round6(es(X_log, y_log)),
            "es_fair" => _round6(_fair_es(X_log, y_log)),
            "vs_p05" => _round6(vs(X_log, y_log; p = 0.5)),
            "vs_p10" => _round6(vs(X_log, y_log; p = 1.0)),
            "crps_edf" => _round6_vec(crps_edf_log),
            "crps_fair" => _round6_vec(crps_fair_log),
            "wis" => _round6_vec(wis_log),
        ),
    )
end

function _build_e1_data()
    rng = MersenneTwister(202601)
    # E1a: 6 origins, 4 horizons, 40 members with strong AR(1) correlation.
    n_orig_a = 6
    d_a = 4
    m_a = 40
    rho = 0.85
    cov_a = [rho^abs(i - j) for i in 1:d_a, j in 1:d_a]
    L_a = Matrix(cholesky(cov_a).L)
    obs_a = Matrix{Float64}(undef, n_orig_a, d_a)
    corr_a = Array{Float64, 3}(undef, n_orig_a, d_a, m_a)
    indep_a = Array{Float64, 3}(undef, n_orig_a, d_a, m_a)
    for o in 1:n_orig_a
        base = 25.0 + 5.0 * o
        mu = Float64[base + 4.0 * h for h in 1:d_a]
        sd = Float64[6.0 + 1.5 * h for h in 1:d_a]
        z_obs = L_a * randn(rng, d_a)
        for h in 1:d_a
            obs_a[o, h] = Float64(max(0, round(Int, mu[h] + sd[h] * z_obs[h])))
        end
        Z = L_a * randn(rng, d_a, m_a)
        for h in 1:d_a
            for k in 1:m_a
                corr_a[o, h, k] = Float64(max(0, round(Int, mu[h] + sd[h] * Z[h, k])))
            end
            perm = randperm(rng, m_a)
            for k in 1:m_a
                indep_a[o, h, k] = corr_a[o, h, perm[k]]
            end
        end
    end

    # E1b: 6 origins, 1 horizon, 30 members illustrating natural vs log1p reversal.
    n_orig_b = 6
    m_b = 30
    obs_b = Float64[4.0, 6.0, 8.0, 400.0, 500.0, 450.0]
    nat_win = Matrix{Float64}(undef, n_orig_b, m_b)
    log_win = Matrix{Float64}(undef, n_orig_b, m_b)
    for o in 1:n_orig_b
        y = obs_b[o]
        if o <= 3
            for k in 1:m_b
                log_win[o, k] = Float64(max(0, round(Int, y + 1.2 * randn(rng))))
                nat_win[o, k] = Float64(max(0, round(Int, y + 14.0 + 2.5 * randn(rng))))
            end
        else
            for k in 1:m_b
                nat_win[o, k] = Float64(max(0, round(Int, y + 12.0 * randn(rng))))
                log_win[o, k] = Float64(
                    max(0, round(Int, 1.2 * y + 20.0 * randn(rng)))
                )
            end
        end
    end
    return (
        n_orig_a = n_orig_a,
        d_a = d_a,
        m_a = m_a,
        obs_a = obs_a,
        corr_a = corr_a,
        indep_a = indep_a,
        n_orig_b = n_orig_b,
        m_b = m_b,
        obs_b = obs_b,
        nat_win = nat_win,
        log_win = log_win,
    )
end

function _score_e1(e1)
    n_orig_a = e1.n_orig_a
    es_corr = Vector{Float64}(undef, n_orig_a)
    es_indep = Vector{Float64}(undef, n_orig_a)
    vs_corr = Vector{Float64}(undef, n_orig_a)
    vs_indep = Vector{Float64}(undef, n_orig_a)
    crps_corr = Float64[]
    crps_indep = Float64[]
    for o in 1:n_orig_a
        y = vec(e1.obs_a[o, :])
        Xc = Matrix{Float64}(e1.corr_a[o, :, :])
        Xi = Matrix{Float64}(e1.indep_a[o, :, :])
        es_corr[o] = es(Xc, y)
        es_indep[o] = es(Xi, y)
        vs_corr[o] = vs(Xc, y; p = 0.5)
        vs_indep[o] = vs(Xi, y; p = 0.5)
        for h in 1:(e1.d_a)
            push!(crps_corr, crps(vec(Xc[h, :]), y[h]; method = :edf))
            push!(crps_indep, crps(vec(Xi[h, :]), y[h]; method = :edf))
        end
    end

    nat_winner_nat = Float64[
        crps(vec(e1.nat_win[o, :]), e1.obs_b[o]; method = :edf) for o in 1:(e1.n_orig_b)
    ]
    log_winner_nat = Float64[
        crps(vec(e1.log_win[o, :]), e1.obs_b[o]; method = :edf) for o in 1:(e1.n_orig_b)
    ]
    nat_winner_log = Float64[
        crps(log1p.(vec(e1.nat_win[o, :])), log1p(e1.obs_b[o]); method = :edf) for
            o in 1:(e1.n_orig_b)
    ]
    log_winner_log = Float64[
        crps(log1p.(vec(e1.log_win[o, :])), log1p(e1.obs_b[o]); method = :edf) for
            o in 1:(e1.n_orig_b)
    ]

    return Dict{String, Any}(
        "E1a" => Dict{String, Any}(
            "model_correlated" => Dict{String, Any}(
                "mean_es_edf" => _round6(mean(es_corr)),
                "mean_vs_p05" => _round6(mean(vs_corr)),
                "mean_crps_edf" => _round6(mean(crps_corr)),
            ),
            "model_independent" => Dict{String, Any}(
                "mean_es_edf" => _round6(mean(es_indep)),
                "mean_vs_p05" => _round6(mean(vs_indep)),
                "mean_crps_edf" => _round6(mean(crps_indep)),
            ),
            "max_marginal_crps_diff" => _round6(maximum(abs.(crps_corr .- crps_indep))),
        ),
        "E1b" => Dict{String, Any}(
            "model_nat_winner" => Dict{String, Any}(
                "mean_crps_natural" => _round6(mean(nat_winner_nat)),
                "mean_crps_log1p" => _round6(mean(nat_winner_log)),
            ),
            "model_log_winner" => Dict{String, Any}(
                "mean_crps_natural" => _round6(mean(log_winner_nat)),
                "mean_crps_log1p" => _round6(mean(log_winner_log)),
            ),
        ),
    )
end

function _build_e2_data()
    rng = MersenneTwister(202602)
    n_orig = 12
    n_hor = 2
    m = 20
    models = String["baseline", "model_good", "model_ratio_trap", "model_partial"]
    obs = Matrix{Float64}(undef, n_orig, n_hor)
    draws = Dict{String, Array{Float64, 3}}()
    for mod in models
        draws[mod] = fill(NaN, n_orig, n_hor, m)
    end
    for o in 1:n_orig
        is_surge = o >= 10
        for h in 1:n_hor
            y = is_surge ? Float64(360 + 20 * (o - 10) + 15 * h) : Float64(30 + o + 3 * h)
            obs[o, h] = y
            for k in 1:m
                draws["baseline"][o, h, k] = Float64(
                    max(0, round(Int, y + (is_surge ? 45.0 : 18.0) * randn(rng)))
                )
                draws["model_good"][o, h, k] = Float64(
                    max(0, round(Int, y + (is_surge ? 18.0 : 9.0) * randn(rng)))
                )
                if is_surge
                    draws["model_ratio_trap"][o, h, k] = Float64(
                        max(0, round(Int, y - 42.0 + 14.0 * randn(rng)))
                    )
                else
                    draws["model_ratio_trap"][o, h, k] = Float64(
                        max(0, round(Int, y + 5.0 * randn(rng)))
                    )
                end
                if !is_surge
                    draws["model_partial"][o, h, k] = Float64(
                        max(0, round(Int, y + 8.0 + 17.0 * randn(rng)))
                    )
                end
            end
        end
    end
    return (n_orig = n_orig, n_hor = n_hor, m = m, models = models, obs = obs, draws = draws)
end

function _score_e2(e2)
    n_orig = e2.n_orig
    n_hor = e2.n_hor
    base_scores = Matrix{Float64}(undef, n_orig, n_hor)
    good_scores = Matrix{Float64}(undef, n_orig, n_hor)
    trap_scores = Matrix{Float64}(undef, n_orig, n_hor)
    part_scores = Float64[]
    part_base_matched = Float64[]
    for o in 1:n_orig
        for h in 1:n_hor
            y = e2.obs[o, h]
            base_scores[o, h] = crps(vec(e2.draws["baseline"][o, h, :]), y; method = :edf)
            good_scores[o, h] = crps(vec(e2.draws["model_good"][o, h, :]), y; method = :edf)
            trap_scores[o, h] = crps(
                vec(e2.draws["model_ratio_trap"][o, h, :]), y; method = :edf
            )
            if o <= 9
                push!(
                    part_scores,
                    crps(vec(e2.draws["model_partial"][o, h, :]), y; method = :edf),
                )
                push!(part_base_matched, base_scores[o, h])
            end
        end
    end

    mean_base_all = mean(base_scores)
    mean_good_all = mean(good_scores)
    mean_trap_all = mean(trap_scores)

    good_diffs_by_origin = Float64[
        mean(good_scores[o, :]) - mean(base_scores[o, :]) for o in 1:n_orig
    ]
    trap_diffs_by_origin = Float64[
        mean(trap_scores[o, :]) - mean(base_scores[o, :]) for o in 1:n_orig
    ]
    boot_good = _paired_origin_block_bootstrap(good_diffs_by_origin)
    boot_trap = _paired_origin_block_bootstrap(trap_diffs_by_origin)

    return Dict{String, Any}(
        "baseline" => Dict{String, Any}(
            "mean_crps" => _round6(mean_base_all),
            "collective_relative_score" => 1.0,
        ),
        "model_good" => Dict{String, Any}(
            "mean_crps" => _round6(mean_good_all),
            "collective_relative_score" => _round6(mean_good_all / mean_base_all),
            "buggy_pointwise_ratio_mean" => _round6(mean(good_scores ./ base_scores)),
            "origin_block_bootstrap" => Dict{String, Any}(
                "mean_diff" => _round6(boot_good.mean_diff),
                "ci_lower" => _round6(boot_good.ci_lower),
                "ci_upper" => _round6(boot_good.ci_upper),
                "prob_better" => _round6(boot_good.prob_better),
            ),
        ),
        "model_ratio_trap" => Dict{String, Any}(
            "mean_crps" => _round6(mean_trap_all),
            "collective_relative_score" => _round6(mean_trap_all / mean_base_all),
            "buggy_pointwise_ratio_mean" => _round6(mean(trap_scores ./ base_scores)),
            "origin_block_bootstrap" => Dict{String, Any}(
                "mean_diff" => _round6(boot_trap.mean_diff),
                "ci_lower" => _round6(boot_trap.ci_lower),
                "ci_upper" => _round6(boot_trap.ci_upper),
                "prob_better" => _round6(boot_trap.prob_better),
            ),
        ),
        "model_partial" => Dict{String, Any}(
            "submitted_targets" => length(part_scores),
            "total_targets" => n_orig * n_hor,
            "mean_crps_submitted" => _round6(mean(part_scores)),
            "matched_baseline_mean_crps" => _round6(mean(part_base_matched)),
            "buggy_unmatched_ratio" => _round6(mean(part_scores) / mean_base_all),
            "matched_collective_relative_score" => _round6(
                mean(part_scores) / mean(part_base_matched)
            ),
        ),
    )
end

function _build_e3_data()
    rng = MersenneTwister(202603)
    n_cal = 20
    m_cal = 50
    cal_models = String["model_calibrated", "model_underdispersed", "model_biased_high"]
    obs_cal = Vector{Float64}(undef, n_cal)
    draws_cal = Dict{String, Matrix{Float64}}(
        mod => Matrix{Float64}(undef, n_cal, m_cal) for mod in cal_models
    )
    for o in 1:n_cal
        mu = 45.0 + 1.5 * o
        sd_true = 10.0
        obs_cal[o] = Float64(max(0, round(Int, mu + sd_true * randn(rng))))
        for k in 1:m_cal
            draws_cal["model_calibrated"][o, k] = Float64(
                max(0, round(Int, mu + sd_true * randn(rng)))
            )
            draws_cal["model_underdispersed"][o, k] = Float64(
                max(0, round(Int, mu + 0.35 * sd_true * randn(rng)))
            )
            draws_cal["model_biased_high"][o, k] = Float64(
                max(0, round(Int, mu + 12.0 + sd_true * randn(rng)))
            )
        end
    end

    n_vin = 10
    m_vin = 40
    vin_models = String["model_realistic", "model_lagged_under"]
    obs_as_of = Vector{Float64}(undef, n_vin)
    obs_matured = Vector{Float64}(undef, n_vin)
    draws_vin = Dict{String, Matrix{Float64}}(
        mod => Matrix{Float64}(undef, n_vin, m_vin) for mod in vin_models
    )
    for o in 1:n_vin
        matured = Float64(100 + 8 * o + round(Int, 5.0 * randn(rng)))
        as_of = Float64(max(0, round(Int, 0.72 * matured + 3.0 * randn(rng))))
        obs_matured[o] = matured
        obs_as_of[o] = as_of
        for k in 1:m_vin
            draws_vin["model_realistic"][o, k] = Float64(
                max(0, round(Int, matured + 8.0 * randn(rng)))
            )
            draws_vin["model_lagged_under"][o, k] = Float64(
                max(0, round(Int, as_of + 6.0 * randn(rng)))
            )
        end
    end

    return (
        n_cal = n_cal,
        m_cal = m_cal,
        cal_models = cal_models,
        obs_cal = obs_cal,
        draws_cal = draws_cal,
        n_vin = n_vin,
        m_vin = m_vin,
        vin_models = vin_models,
        obs_as_of = obs_as_of,
        obs_matured = obs_matured,
        draws_vin = draws_vin,
    )
end

function _score_e3(e3)
    cal_out = Dict{String, Any}()
    for mod in e3.cal_models
        samples = Vector{Float64}[vec(e3.draws_cal[mod][o, :]) for o in 1:(e3.n_cal)]
        cov50 = _empirical_coverage(samples, e3.obs_cal, 0.5)
        cov90 = _empirical_coverage(samples, e3.obs_cal, 0.9)
        bias = _funk_bias(samples, e3.obs_cal)
        pit = _czado_pit_bins(samples, e3.obs_cal; nbins = 10)
        cal_out[mod] = Dict{String, Any}(
            "coverage_50" => _round6(cov50),
            "coverage_90" => _round6(cov90),
            "funk_bias" => _round6(bias),
            "czado_pit_10bins" => _round6_vec(pit),
        )
    end

    vin_out = Dict{String, Any}()
    for mod in e3.vin_models
        crps_as_of = Float64[
            crps(vec(e3.draws_vin[mod][o, :]), e3.obs_as_of[o]; method = :edf) for
                o in 1:(e3.n_vin)
        ]
        crps_matured = Float64[
            crps(vec(e3.draws_vin[mod][o, :]), e3.obs_matured[o]; method = :edf) for
                o in 1:(e3.n_vin)
        ]
        vin_out[mod] = Dict{String, Any}(
            "mean_crps_as_of_origin" => _round6(mean(crps_as_of)),
            "mean_crps_matured" => _round6(mean(crps_matured)),
        )
    end

    return Dict{String, Any}("calibration" => cal_out, "vintage" => vin_out)
end

function _write_e0_csvs(data_dir::AbstractString, e0)
    open(joinpath(data_dir, "E0_ensemble.csv"), "w") do io
        println(io, "horizon,member,value")
        d, m = size(e0.X)
        for h in 1:d, k in 1:m
            println(io, "$(h),$(k),$(Int(e0.X[h, k]))")
        end
    end
    open(joinpath(data_dir, "E0_quantiles.csv"), "w") do io
        println(io, "horizon,quantile,value")
        d = size(e0.q_mat, 1)
        for h in 1:d, (qi, q) in enumerate(_FE_Q_LEVELS)
            println(io, "$(h),$(@sprintf("%.2f", q)),$(@sprintf("%.6f", e0.q_mat[h, qi]))")
        end
    end
    open(joinpath(data_dir, "E0_observations.csv"), "w") do io
        println(io, "obs_id,horizon,value")
        for obs_id in e0.obs_order
            y = e0.obs[obs_id]
            for h in eachindex(y)
                println(io, "$(obs_id),$(h),$(Int(y[h]))")
            end
        end
    end
    return nothing
end

function _write_e1_csvs(data_dir::AbstractString, e1)
    open(joinpath(data_dir, "E1a_forecasts.csv"), "w") do io
        println(io, "origin,model,horizon,member,value")
        for (label, arr) in
            (("model_correlated", e1.corr_a), ("model_independent", e1.indep_a))
            for o in 1:(e1.n_orig_a), h in 1:(e1.d_a), k in 1:(e1.m_a)
                println(io, "$(o),$(label),$(h),$(k),$(Int(arr[o, h, k]))")
            end
        end
    end
    open(joinpath(data_dir, "E1a_observations.csv"), "w") do io
        println(io, "origin,horizon,value")
        for o in 1:(e1.n_orig_a), h in 1:(e1.d_a)
            println(io, "$(o),$(h),$(Int(e1.obs_a[o, h]))")
        end
    end
    open(joinpath(data_dir, "E1b_forecasts.csv"), "w") do io
        println(io, "origin,model,horizon,member,value")
        for (label, mat) in
            (("model_nat_winner", e1.nat_win), ("model_log_winner", e1.log_win))
            for o in 1:(e1.n_orig_b), k in 1:(e1.m_b)
                println(io, "$(o),$(label),1,$(k),$(Int(mat[o, k]))")
            end
        end
    end
    open(joinpath(data_dir, "E1b_observations.csv"), "w") do io
        println(io, "origin,horizon,value")
        for o in 1:(e1.n_orig_b)
            println(io, "$(o),1,$(Int(e1.obs_b[o]))")
        end
    end
    return nothing
end

function _write_e2_csvs(data_dir::AbstractString, e2)
    open(joinpath(data_dir, "E2_forecasts.csv"), "w") do io
        println(io, "origin,horizon,model,member,value")
        for mod in e2.models
            arr = e2.draws[mod]
            for o in 1:(e2.n_orig), h in 1:(e2.n_hor), k in 1:(e2.m)
                val = arr[o, h, k]
                isnan(val) && continue
                println(io, "$(o),$(h),$(mod),$(k),$(Int(val))")
            end
        end
    end
    open(joinpath(data_dir, "E2_observations.csv"), "w") do io
        println(io, "origin,horizon,value")
        for o in 1:(e2.n_orig), h in 1:(e2.n_hor)
            println(io, "$(o),$(h),$(Int(e2.obs[o, h]))")
        end
    end
    return nothing
end

function _write_e3_csvs(data_dir::AbstractString, e3)
    open(joinpath(data_dir, "E3_calibration_forecasts.csv"), "w") do io
        println(io, "origin,model,member,value")
        for mod in e3.cal_models
            mat = e3.draws_cal[mod]
            for o in 1:(e3.n_cal), k in 1:(e3.m_cal)
                println(io, "$(o),$(mod),$(k),$(Int(mat[o, k]))")
            end
        end
    end
    open(joinpath(data_dir, "E3_calibration_observations.csv"), "w") do io
        println(io, "origin,value")
        for o in 1:(e3.n_cal)
            println(io, "$(o),$(Int(e3.obs_cal[o]))")
        end
    end
    open(joinpath(data_dir, "E3_vintage_forecasts.csv"), "w") do io
        println(io, "origin,model,member,value")
        for mod in e3.vin_models
            mat = e3.draws_vin[mod]
            for o in 1:(e3.n_vin), k in 1:(e3.m_vin)
                println(io, "$(o),$(mod),$(k),$(Int(mat[o, k]))")
            end
        end
    end
    open(joinpath(data_dir, "E3_vintage_observations.csv"), "w") do io
        println(io, "origin,y_as_of_origin,y_matured")
        for o in 1:(e3.n_vin)
            println(io, "$(o),$(Int(e3.obs_as_of[o])),$(Int(e3.obs_matured[o]))")
        end
    end
    return nothing
end

"""
    generate_forecast_evaluation_fixtures(fixtures_dir::AbstractString = ...) -> String

Deterministically generate all static CSV/JSON verification fixtures (`E0`, `E1`,
`E2`, `E3`) and `SHA256SUMS` for `forecast-evaluation` using `ScoringRules.jl`.

# Arguments
- `fixtures_dir::AbstractString`: Target fixture root directory. Defaults to `skills/forecast-evaluation/assets/fixtures/`.

# Returns
- `String`: Path to the generated `SHA256SUMS` manifest.

# Examples
```jldoctest
julia> mktempdir() do dir
           sums = generate_forecast_evaluation_fixtures(dir)
           isfile(sums) && isempty(verify_sha256sums(sums))
       end
true
```
"""
function generate_forecast_evaluation_fixtures(
        fixtures_dir::AbstractString = joinpath(
            something(pkgdir(EpiAwareSkills), pwd()),
            "skills",
            "forecast-evaluation",
            "assets",
            "fixtures",
        ),
    )::String
    data_dir = joinpath(fixtures_dir, "data")
    tier1_dir = joinpath(fixtures_dir, "reference", "tier1")
    tier2_dir = joinpath(fixtures_dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(tier1_dir)
    mkpath(tier2_dir)

    e0 = _build_e0_data()
    e1 = _build_e1_data()
    e2 = _build_e2_data()
    e3 = _build_e3_data()

    _write_e0_csvs(data_dir, e0)
    _write_e1_csvs(data_dir, e1)
    _write_e2_csvs(data_dir, e2)
    _write_e3_csvs(data_dir, e3)

    manifest = Dict{String, Any}(
        "schema_version" => 1,
        "orientation" => "lower_is_better",
        "quantile_levels" => _FE_Q_LEVELS,
        "scales" => String["natural", "log1p"],
        "edf_vs_fair" => "ScoringRules.crps/es use EDF (1/m^2); fair uses 1/(m*(m-1)).",
        "scenarios" => Dict{String, Any}(
            "E0" => "Deterministic 4x20 matrix at 3 observation vectors (Tier 1 exact parity).",
            "E1a" => "Correlated vs horizon-permuted independent ensembles with equal marginals.",
            "E1b" => "Scale reversal between natural and log1p CRPS.",
            "E2" => "Collective relative score vs pointwise ratio trap and unmatched targets.",
            "E3" => "Empirical coverage, Czado non-randomised PIT, Funk bias, and vintage reversal.",
        ),
    )
    _write_json(joinpath(data_dir, "manifest.json"), manifest)

    e0_ref = Dict{String, Any}(
        "observations" => Dict{String, Any}(
            obs_id => _score_e0(e0.X, e0.q_mat, e0.obs[obs_id]) for
                obs_id in e0.obs_order
        ),
        "property_checks" => Dict{String, Any}(
            "es_d1_equals_crps" => Dict{String, Any}(
                "x" => Float64[1.0, 3.0, 7.0, 12.0, 18.0],
                "y" => 6.0,
                "expected" => _round6(crps(Float64[1.0, 3.0, 7.0, 12.0, 18.0], 6.0)),
            ),
            "point_mass_crps" => Dict{String, Any}(
                "c" => 10.0,
                "m" => 12,
                "y" => 14.5,
                "expected" => 4.5,
            ),
            "vs_shift" => 5.0,
            "wis_check" => Dict{String, Any}(
                "q_levels" => _FE_Q_LEVELS,
                "q_vals" => vec(e0.q_mat[1, :]),
                "y" => e0.obs["obs_central"][1],
                "expected_wis" => _round6(
                    2.0 * quantile_score(
                        _FE_Q_LEVELS, vec(e0.q_mat[1, :]), e0.obs["obs_central"][1]
                    ),
                ),
            ),
            "baseline_self_ratio" => 1.0,
        ),
    )
    _write_json(joinpath(tier1_dir, "E0_tier1_reference.json"), e0_ref)
    _write_json(joinpath(tier2_dir, "E1_reference.json"), _score_e1(e1))
    _write_json(joinpath(tier2_dir, "E2_reference.json"), _score_e2(e2))
    _write_json(joinpath(tier2_dir, "E3_reference.json"), _score_e3(e3))

    readme_text = """# Forecast Evaluation Canonical Fixtures

    This directory holds static CSV and JSON fixtures for verifying forecast scoring, calibration, relative scoring, and vintage discipline.

    ## Contents

    - `data/manifest.json`: Scenario metadata, quantile grid, and scoring conventions.
    - `data/E0_*.csv`: Single `4 x 20` ensemble matrix, `7`-level quantile table, and three observation vectors.
    - `data/E1a_*.csv` and `data/E1b_*.csv`: Trajectory correlation and natural-versus-`log1p` scale-reversal ensembles.
    - `data/E2_*.csv`: Multi-origin ensemble forecasts demonstrating collective relative scores, pointwise ratio traps, unmatched targets, and origin-block bootstrapping.
    - `data/E3_*.csv`: Calibration ensembles (`model_calibrated`, `model_underdispersed`, `model_biased_high`) and vintage observations (`y_as_of_origin`, `y_matured`).
    - `reference/tier1/`: Deterministic exact scores for `E0` and held-out algebraic identities.
    - `reference/tier2/`: Blind commit-before-reveal reference outputs for `E1`, `E2`, and `E3`.
    - `SHA256SUMS`: Integrity manifest verified with `shasum -a 256 -c SHA256SUMS`.
    """
    write(joinpath(fixtures_dir, "README.md"), readme_text)

    return write_sha256sums(fixtures_dir)
end

"""
    verify_forecast_evaluation_fixtures(fixtures_dir::AbstractString = ...) -> NamedTuple

Verify `ScoringRules.jl` algebraic self-checks and Tier 1/Tier 2 fixture
consistency against `fixtures_dir`.

# Arguments
- `fixtures_dir::AbstractString`: Path to the `forecast-evaluation` fixture root.

# Returns
- `NamedTuple`: Summary flags `(ok, errors, ...)` for property and scenario assertions.

# Examples
```jldoctest
julia> mktempdir() do dir
           generate_forecast_evaluation_fixtures(dir)
           verify_forecast_evaluation_fixtures(dir).ok
       end
true
```
"""
function verify_forecast_evaluation_fixtures(
        fixtures_dir::AbstractString = joinpath(
            something(pkgdir(EpiAwareSkills), pwd()),
            "skills",
            "forecast-evaluation",
            "assets",
            "fixtures",
        ),
    )
    errors = String[]
    append!(errors, verify_sha256sums(joinpath(fixtures_dir, "SHA256SUMS")))

    e0 = _build_e0_data()
    e1 = _build_e1_data()
    e2 = _build_e2_data()
    e3 = _build_e3_data()

    t1 = JSON.parsefile(joinpath(fixtures_dir, "reference", "tier1", "E0_tier1_reference.json"))
    r1 = JSON.parsefile(joinpath(fixtures_dir, "reference", "tier2", "E1_reference.json"))
    r2 = JSON.parsefile(joinpath(fixtures_dir, "reference", "tier2", "E2_reference.json"))
    r3 = JSON.parsefile(joinpath(fixtures_dir, "reference", "tier2", "E3_reference.json"))

    # 1. Held-out property-based self-checks.
    x_1d = Float64[1.0, 3.0, 7.0, 12.0, 18.0]
    y_1d = 6.0
    es_d1_equals_crps = isapprox(
        es(reshape(x_1d, 1, :), Float64[y_1d]),
        crps(x_1d, y_1d; method = :edf);
        atol = 1.0e-12,
    ) && isapprox(
        _fair_es(reshape(x_1d, 1, :), Float64[y_1d]),
        _fair_crps(x_1d, y_1d);
        atol = 1.0e-12,
    )
    es_d1_equals_crps || push!(errors, "Property failed: ES(d=1) != CRPS")

    point_mass_crps = isapprox(
        crps(fill(10.0, 12), 14.5; method = :edf),
        abs(14.5 - 10.0);
        atol = 1.0e-12,
    )
    point_mass_crps || push!(errors, "Property failed: point-mass CRPS != |y - c|")

    shift = 5.0
    y_shift = e0.obs["obs_central"]
    vs_shift_invariance = isapprox(
        vs(e0.X .+ shift, y_shift .+ shift; p = 0.5),
        vs(e0.X, y_shift; p = 0.5);
        atol = 1.0e-12,
    )
    vs_shift_invariance || push!(errors, "Property failed: VS not shift-invariant")

    q_row = vec(e0.q_mat[1, :])
    wis_normalisation = isapprox(
        _wis_from_quantiles(_FE_Q_LEVELS, q_row, y_shift[1]),
        2.0 * quantile_score(_FE_Q_LEVELS, q_row, y_shift[1]);
        atol = 1.0e-12,
    )
    wis_normalisation || push!(errors, "Property failed: WIS != 2 * quantile_score")

    baseline_self_ratio = isapprox(
        Float64(r2["baseline"]["collective_relative_score"]), 1.0; atol = 1.0e-12
    )
    baseline_self_ratio || push!(errors, "Property failed: baseline self-ratio != 1")

    # 2. E0 Tier 1 parity across all 3 obs vectors and both scales.
    e0_tier1_ok = true
    for obs_id in e0.obs_order
        computed = _score_e0(e0.X, e0.q_mat, e0.obs[obs_id])
        ref = t1["observations"][obs_id]
        for sc in ("natural", "log1p")
            for k in ("es_edf", "es_fair", "vs_p05", "vs_p10")
                if !isapprox(Float64(computed[sc][k]), Float64(ref[sc][k]); atol = 1.0e-6)
                    e0_tier1_ok = false
                    push!(errors, "E0 mismatch on $obs_id/$sc/$k")
                end
            end
            for k in ("crps_edf", "crps_fair", "wis")
                cv = Float64[Float64(v) for v in computed[sc][k]]
                rv = Float64[Float64(v) for v in ref[sc][k]]
                if !isapprox(cv, rv; atol = 1.0e-6)
                    e0_tier1_ok = false
                    push!(errors, "E0 vector mismatch on $obs_id/$sc/$k")
                end
            end
        end
    end

    # 3. E1 correlation separation & natural-vs-log1p reversal.
    s1 = _score_e1(e1)
    e1_correlation_ok =
        s1["E1a"]["max_marginal_crps_diff"] < 1.0e-12 &&
        s1["E1a"]["model_correlated"]["mean_es_edf"] <
        s1["E1a"]["model_independent"]["mean_es_edf"] &&
        s1["E1a"]["model_correlated"]["mean_vs_p05"] <
        s1["E1a"]["model_independent"]["mean_vs_p05"] &&
        isapprox(
        Float64(s1["E1a"]["model_correlated"]["mean_es_edf"]),
        Float64(r1["E1a"]["model_correlated"]["mean_es_edf"]);
        atol = 1.0e-6,
    )
    e1_correlation_ok || push!(errors, "E1a correlation check failed")

    e1_scale_reversal_ok =
        s1["E1b"]["model_nat_winner"]["mean_crps_natural"] <
        s1["E1b"]["model_log_winner"]["mean_crps_natural"] &&
        s1["E1b"]["model_log_winner"]["mean_crps_log1p"] <
        s1["E1b"]["model_nat_winner"]["mean_crps_log1p"] &&
        isapprox(
        Float64(s1["E1b"]["model_log_winner"]["mean_crps_log1p"]),
        Float64(r1["E1b"]["model_log_winner"]["mean_crps_log1p"]);
        atol = 1.0e-6,
    )
    e1_scale_reversal_ok || push!(errors, "E1b scale-reversal check failed")

    # 4. E2 collective relative score vs pointwise ratio trap, unmatched targets, bootstrap.
    s2 = _score_e2(e2)
    e2_collective_score_ok =
        s2["model_good"]["collective_relative_score"] < 1.0 &&
        s2["model_ratio_trap"]["buggy_pointwise_ratio_mean"] < 1.0 &&
        s2["model_ratio_trap"]["collective_relative_score"] > 1.0 &&
        isapprox(
        Float64(s2["model_ratio_trap"]["collective_relative_score"]),
        Float64(r2["model_ratio_trap"]["collective_relative_score"]);
        atol = 1.0e-6,
    )
    e2_collective_score_ok || push!(errors, "E2 collective relative score check failed")

    e2_unmatched_target_ok =
        s2["model_partial"]["buggy_unmatched_ratio"] < 1.0 &&
        s2["model_partial"]["matched_collective_relative_score"] > 1.0
    e2_unmatched_target_ok || push!(errors, "E2 unmatched-target check failed")

    e2_bootstrap_ok =
        s2["model_good"]["origin_block_bootstrap"]["ci_upper"] < 0.0 &&
        isapprox(
        Float64(s2["model_good"]["origin_block_bootstrap"]["ci_lower"]),
        Float64(r2["model_good"]["origin_block_bootstrap"]["ci_lower"]);
        atol = 1.0e-6,
    )
    e2_bootstrap_ok || push!(errors, "E2 origin-block bootstrap check failed")

    # 5. E3 calibration, PIT, Funk bias, and vintage reversal.
    s3 = _score_e3(e3)
    cal_c = s3["calibration"]["model_calibrated"]
    cal_u = s3["calibration"]["model_underdispersed"]
    cal_b = s3["calibration"]["model_biased_high"]
    pit_u = Float64[Float64(v) for v in cal_u["czado_pit_10bins"]]
    pit_b = Float64[Float64(v) for v in cal_b["czado_pit_10bins"]]
    e3_calibration_ok =
        0.75 <= cal_c["coverage_90"] <= 1.0 &&
        abs(cal_c["funk_bias"]) < 0.25 &&
        cal_u["coverage_90"] < 0.65 &&
        (pit_u[1] + pit_u[10]) > (pit_u[5] + pit_u[6]) &&
        cal_b["funk_bias"] > 0.35 &&
        sum(pit_b[1:3]) > sum(pit_b[8:10]) &&
        isapprox(
        Float64(cal_b["funk_bias"]),
        Float64(r3["calibration"]["model_biased_high"]["funk_bias"]);
        atol = 1.0e-6,
    )
    e3_calibration_ok || push!(errors, "E3 calibration/PIT/Funk bias check failed")

    vin = s3["vintage"]
    e3_vintage_reversal_ok =
        vin["model_lagged_under"]["mean_crps_as_of_origin"] <
        vin["model_realistic"]["mean_crps_as_of_origin"] &&
        vin["model_realistic"]["mean_crps_matured"] <
        vin["model_lagged_under"]["mean_crps_matured"]
    e3_vintage_reversal_ok || push!(errors, "E3 vintage reversal check failed")

    return (
        ok = isempty(errors),
        errors = errors,
        es_d1_equals_crps = es_d1_equals_crps,
        point_mass_crps = point_mass_crps,
        vs_shift_invariance = vs_shift_invariance,
        wis_normalisation = wis_normalisation,
        baseline_self_ratio = baseline_self_ratio,
        e0_tier1_ok = e0_tier1_ok,
        e1_correlation_ok = e1_correlation_ok,
        e1_scale_reversal_ok = e1_scale_reversal_ok,
        e2_collective_score_ok = e2_collective_score_ok,
        e2_unmatched_target_ok = e2_unmatched_target_ok,
        e2_bootstrap_ok = e2_bootstrap_ok,
        e3_calibration_ok = e3_calibration_ok,
        e3_vintage_reversal_ok = e3_vintage_reversal_ok,
    )
end
