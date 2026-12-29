# Checks the committed fixtures as a user would, not using the code that made
# them.
# Keep it independent: do not import the package that holds the generators, and
# keep `_nb2_loglik` and `_chain_ladder_pmf` by hand, so that a mistake in the
# generators, or in a package they use, is caught here.
using CensoredDistributions: ExponentiallyTilted, primary_censored
using ComposableRecurrences: Convolution, Recurrence
using Distributions: Gamma, LogNormal, NegativeBinomial, Normal, Poisson,
    Uniform, ccdf, cdf, fit_mle, logpdf, mean, std, truncated
using JSON: JSON
using Optim: LBFGS, Optim, optimize
using Printf: @sprintf
using ScoringRules: crps, es, quantile_score, vs
using Statistics: mean as stat_mean, quantile as stat_quantile

function _read_csv_rows(path::AbstractString)
    lines = readlines(path)
    header = String.(split(strip(lines[1]), ','))
    rows = Vector{Dict{String, String}}()
    for line in @view lines[2:end]
        s = strip(line)
        isempty(s) && continue
        vals = split(s, ',')
        row = Dict{String, String}()
        for (k, v) in zip(header, vals)
            row[k] = String(strip(v))
        end
        push!(rows, row)
    end
    return rows
end

function _make_delay_dist(spec::AbstractDict)
    fam = string(spec["family"])
    p = spec["params"]
    if fam == "LogNormal"
        return LogNormal(Float64(p["meanlog"]), Float64(p["sdlog"]))
    elseif fam == "Gamma"
        return Gamma(Float64(p["shape"]), Float64(p["scale"]))
    elseif fam == "Normal"
        return Normal(Float64(p["mean"]), Float64(p["sd"]))
    end
    error("Unsupported delay family: $fam")
end

function _delay_loglik(rows, dist, ascertainment::String, growth_r::Union{Nothing, Float64})
    ll = 0.0
    for r in rows
        pl = parse(Float64, r["p_lower"])
        pu = parse(Float64, r["p_upper"])
        wp = pu - pl
        pe = if growth_r !== nothing && wp > 1.0 + 1.0e-9
            ExponentiallyTilted(0.0, wp, growth_r)
        else
            Uniform(0.0, wp)
        end
        pc = primary_censored(dist, pe)
        rc = parse(Int, r["is_right_censored"])
        if ascertainment == "primary" && rc == 1
            cutoff = parse(Float64, r["obs_cutoff"])
            p = max(ccdf(pc, cutoff - pl), 1.0e-300)
            ll += log(p)
        else
            sl = parse(Float64, r["s_lower"])
            su = parse(Float64, r["s_upper"])
            if ascertainment == "secondary"
                cutoff = parse(Float64, r["obs_cutoff"])
                su_clip = min(su, cutoff)
                denom = max(cdf(pc, cutoff - pl), 1.0e-300)
                num = max(cdf(pc, su_clip - pl) - cdf(pc, sl - pl), 1.0e-300)
                ll += log(num) - log(denom)
            else
                prob = max(cdf(pc, su - pl) - cdf(pc, sl - pl), 1.0e-300)
                ll += log(prob)
            end
        end
    end
    return ll
end

function _verify_delay_fixtures(root::AbstractString)
    base = joinpath(root, "skills", "delay-distribution", "assets", "fixtures")
    manifest = JSON.parse(read(joinpath(base, "data", "manifest.json"), String))
    out = Vector{Dict{String, Any}}()

    for fx in manifest["fixtures"]
        fid = string(fx["id"])
        asc = string(fx["ascertainment"])
        growth_r = haskey(fx, "growth_rate_r") ? Float64(fx["growth_rate_r"]) : nothing
        rows = _read_csv_rows(joinpath(base, split(string(fx["file"]), '/')...))
        t1 = JSON.parse(read(joinpath(base, split(string(fx["tier1_reference"]), '/')...), String))
        t2 = JSON.parse(read(joinpath(base, split(string(fx["tier2_reference"]), '/')...), String))

        ep = t1["eval_points"]
        # F1e has wide primary window (w_P = 7) under rapid growth -> tilted primary.
        # C4 has w_P = 1 -> Uniform(0, 1) primary per Tier 1 likelihood_convention.
        r_eval = fid == "F1e_dic_tilted_primary" ? growth_r : nothing
        eval_pt(pt_dict) = _delay_loglik(rows, _make_delay_dist(pt_dict), asc, r_eval)

        lla = eval_pt(ep["theta_a"])
        llb = eval_pt(ep["theta_b"])
        llc = eval_pt(ep["theta_c"])
        ref_ll = t1["dataset_loglik"]
        ok_ab = isapprox(lla - llb, Float64(ref_ll["delta_ll_a_minus_b"]); rtol = 1.0e-4, atol = 1.0e-3)
        ok_ac = isapprox(lla - llc, Float64(ref_ll["delta_ll_a_minus_c"]); rtol = 1.0e-4, atol = 1.0e-3)
        passed = ok_ab && ok_ac
        detail = @sprintf("Tier1 delta_ll err=(%.2e, %.2e)", abs((lla - llb) - Float64(ref_ll["delta_ll_a_minus_b"])), abs((lla - llc) - Float64(ref_ll["delta_ll_a_minus_c"])))

        # Also verify Tier 2 MLE recovery on C1 and C4.
        if fid == "C1_dic_daily_short"
            res = optimize(x -> -_delay_loglik(rows, LogNormal(x[1], exp(x[2])), asc, nothing), [0.0, log(0.8)], LBFGS())
            d_hat = LogNormal(Optim.minimizer(res)[1], exp(Optim.minimizer(res)[2]))
            ref_mle = t2["reference_mle_by_family"]["LogNormal"]
            ok_mle = isapprox(mean(d_hat), Float64(ref_mle["mean"]); rtol = 1.0e-3) &&
                isapprox(std(d_hat), Float64(ref_mle["sd"]); rtol = 1.0e-3)
            passed = passed && ok_mle
            detail *= @sprintf("; Tier2 MLE mean=%.4f (ref=%.4f)", mean(d_hat), Float64(ref_mle["mean"]))

            # Negative control: midpoint + 0.5 continuous fit must fail Tier 2 tolerance.
            mids = [max((parse(Float64, r["s_lower"]) - parse(Float64, r["p_lower"])) + 0.5, 1.0e-6) for r in rows]
            d_mid = fit_mle(LogNormal, mids)
            z_mid = abs(mean(d_mid) - Float64(ref_mle["mean"])) / Float64(ref_mle["se"]["mean"])
            push!(
                out,
                Dict(
                    "language" => "julia",
                    "domain" => "delay-distribution",
                    "fixture" => fid,
                    "kind" => "negative_control",
                    "passed" => z_mid > 3.0,
                    "detail" => @sprintf("midpoint+0.5 rejected (z=%.1f > 3)", z_mid),
                ),
            )
        elseif fid == "C4_outbreak_trunc_partial"
            # Fit with uniform primary + right truncation (valid C4 path).
            res = optimize(x -> -_delay_loglik(rows, LogNormal(x[1], exp(x[2])), "secondary", nothing), [1.0, log(0.5)], LBFGS())
            d_hat = LogNormal(Optim.minimizer(res)[1], exp(Optim.minimizer(res)[2]))
            ref_mle = t2["reference_mle_by_family"]["LogNormal"]
            z_mean = abs(mean(d_hat) - Float64(ref_mle["mean"])) / Float64(ref_mle["se"]["mean"])
            ok_mle = z_mean <= 1.0
            passed = passed && ok_mle
            detail *= @sprintf("; Tier2 trunc MLE mean=%.3f (z=%.2f)", mean(d_hat), z_mean)

            # Negative control: ignoring right truncation must severely underestimate mean.
            res_bad = optimize(x -> -_delay_loglik(rows, LogNormal(x[1], exp(x[2])), "complete", nothing), [1.0, log(0.5)], LBFGS())
            d_bad = LogNormal(Optim.minimizer(res_bad)[1], exp(Optim.minimizer(res_bad)[2]))
            z_bad = (mean(d_bad) - Float64(ref_mle["mean"])) / Float64(ref_mle["se"]["mean"])
            push!(
                out,
                Dict(
                    "language" => "julia",
                    "domain" => "delay-distribution",
                    "fixture" => fid,
                    "kind" => "negative_control",
                    "passed" => z_bad < -3.0,
                    "detail" => @sprintf("unadjusted truncation rejected (z=%.1f < -3)", z_bad),
                ),
            )
        end

        push!(
            out,
            Dict(
                "language" => "julia",
                "domain" => "delay-distribution",
                "fixture" => fid,
                "kind" => "positive",
                "passed" => passed,
                "detail" => detail,
            ),
        )
    end
    return out
end

function _nb2_loglik(
        y::AbstractVector{<:Integer},
        mu::AbstractVector{<:Real},
        phi::Real,
    )
    ll = 0.0
    for (yi, mi) in zip(y, mu)
        m = max(mi, 1.0e-12)
        p = phi / (phi + m)
        ll += logpdf(NegativeBinomial(phi, p), yi)
    end
    return ll
end

function _rt_expected_counts(
        R::AbstractVector{<:Real},
        seed_hist::AbstractVector{<:Real},
        gi_lag1::AbstractVector{<:Real},
        obs_lag0::AbstractVector{<:Real};
        trunc_cdf::Union{Nothing, AbstractVector{<:Real}} = nothing,
        dow::Union{Nothing, AbstractVector{<:Integer}} = nothing,
        dow_mult::Union{Nothing, AbstractVector{<:Real}} = nothing,
    )
    T = length(R)
    I_t = Recurrence(gi_lag1)(R; history = seed_hist)
    mu = Convolution(obs_lag0)(I_t; history = seed_hist)
    if trunc_cdf !== nothing
        comp = [T - t >= length(trunc_cdf) ? 1.0 : trunc_cdf[T - t + 1] for t in 1:T]
        mu = mu .* comp
    end
    if dow !== nothing && dow_mult !== nothing
        mu = [mu[t] * dow_mult[dow[t]] for t in 1:T]
    end
    return I_t, mu
end

function _verify_rt_fixtures(root::AbstractString)
    base = joinpath(root, "skills", "rt-estimation", "assets", "fixtures")
    manifest = JSON.parse(read(joinpath(base, "data", "manifest.json"), String))
    out = Vector{Dict{String, Any}}()

    for fx in manifest["fixtures"]
        fid = string(fx["id"])
        rows = _read_csv_rows(joinpath(base, split(string(fx["csv"]), '/')...))
        y = [parse(Int, r["observed_cases"]) for r in rows]
        dow = [parse(Int, r["dow"]) for r in rows]
        gi = Float64.(fx["gi_pmf_lag1"])
        obs = Float64.(fx["obs_delay_pmf_lag0"])
        tcdf = haskey(fx, "truncation_cdf_lag0") ? Float64.(fx["truncation_cdf_lag0"]) : nothing

        t1 = JSON.parse(read(joinpath(base, "reference", "tier1", "$fid.json"), String))
        seed_hist = Float64.(t1["seed_history_oldest_first"])
        dow_mult = t1["test_dow_mult"] === nothing ? nothing : Float64.(t1["test_dow_mult"])
        sample_days = Int.(t1["sample_days"])

        lls = Dict{String, Float64}()
        I_ok = true
        for k in ("a", "b", "c")
            tr = t1["trajectories"][k]
            R_vec = Float64.(tr["R"])
            phi = Float64(tr["phi"])
            I_t, mu = _rt_expected_counts(
                R_vec, seed_hist, gi, obs;
                trunc_cdf = tcdf, dow = dow, dow_mult = dow_mult,
            )
            lls[k] = _nb2_loglik(y, mu, phi)
            ref_I = Float64.(tr["I_t_sample"])
            I_ok = I_ok && all(
                isapprox(I_t[d], rI; rtol = 1.0e-5) for (d, rI) in zip(sample_days, ref_I)
            )
        end

        ref_dl = t1["delta_loglik"]
        ok_ab = isapprox(lls["a"] - lls["b"], Float64(ref_dl["a_minus_b"]); rtol = 1.0e-4, atol = 1.0e-3)
        ok_ac = isapprox(lls["a"] - lls["c"], Float64(ref_dl["a_minus_c"]); rtol = 1.0e-4, atol = 1.0e-3)
        passed = I_ok && ok_ab && ok_ac
        detail = @sprintf("Tier1 I_t=%s delta_ll err=(%.2e, %.2e)", I_ok, abs((lls["a"] - lls["b"]) - Float64(ref_dl["a_minus_b"])), abs((lls["a"] - lls["c"]) - Float64(ref_dl["a_minus_c"])))

        push!(
            out,
            Dict(
                "language" => "julia",
                "domain" => "rt-estimation",
                "fixture" => fid,
                "kind" => "positive",
                "passed" => passed,
                "detail" => detail,
            ),
        )

        # Negative control on R1: shifting GI to lag-0 (off-by-1) must fail Tier 1 delta_loglik.
        if fid == "R1_step_change_delayed"
            tr_a = t1["trajectories"]["a"]
            tr_b = t1["trajectories"]["b"]
            gi_shifted = vcat(0.0, gi[1:(end - 1)])
            _, mu_a_bad = _rt_expected_counts(Float64.(tr_a["R"]), seed_hist, gi_shifted, obs)
            _, mu_b_bad = _rt_expected_counts(Float64.(tr_b["R"]), seed_hist, gi_shifted, obs)
            dl_bad = _nb2_loglik(y, mu_a_bad, Float64(tr_a["phi"])) - _nb2_loglik(y, mu_b_bad, Float64(tr_b["phi"]))
            rel_err = abs(dl_bad - Float64(ref_dl["a_minus_b"])) / abs(Float64(ref_dl["a_minus_b"]))
            push!(
                out,
                Dict(
                    "language" => "julia",
                    "domain" => "rt-estimation",
                    "fixture" => fid,
                    "kind" => "negative_control",
                    "passed" => rel_err > 0.05,
                    "detail" => @sprintf("lag-0 GI shift rejected (rel_err=%.3f)", rel_err),
                ),
            )
        end
    end
    return out
end

function _chain_ladder_pmf(mat::Matrix{Union{Missing, Float64}})
    T, D1 = size(mat)
    D = D1 - 1
    ratios = ones(Float64, D)
    for d in 1:D
        num = 0.0
        den = 0.0
        for t in 1:T
            val = mat[t, d + 1]
            val === missing && continue
            any(ismissing, @view mat[t, 1:d]) && continue
            cum_prev = sum(Float64(mat[t, k]) for k in 1:d)
            num += Float64(val)
            den += cum_prev
        end
        ratios[d] = den > 0 ? 1.0 + num / den : 1.0
    end
    F = ones(Float64, D1)
    for d in 0:(D - 1)
        F[d + 1] = prod(1.0 / ratios[j] for j in (d + 1):D)
    end
    pmf = zeros(Float64, D1)
    pmf[1] = F[1]
    for d in 1:D
        pmf[d + 1] = F[d + 1] - F[d]
    end
    return pmf, F
end

function _verify_nowcasting_fixtures(root::AbstractString)
    base = joinpath(root, "skills", "nowcasting", "assets", "fixtures")
    manifest = JSON.parse(read(joinpath(base, "data", "manifest.json"), String))
    t1 = JSON.parse(read(joinpath(base, "reference", "tier1", "tier1_checks.json"), String))
    out = Vector{Dict{String, Any}}()

    # Tier 1a: 5x4 conditioned chain-ladder identity + stationary double-interval-censored completeness.
    toy = t1["tier1a_completeness"]["conditioned_chain_ladder_toy"]
    toy_rows = toy["rows_t1_to_t5"]
    mat = Matrix{Union{Missing, Float64}}(missing, 5, 4)
    for i in 1:5, j in 1:4
        v = toy_rows[i][j]
        mat[i, j] = v === nothing ? missing : Float64(v)
    end
    pmf_cl, _ = _chain_ladder_pmf(mat)
    ref_cl = Float64.(toy["exact_conditioned_pmf"])
    ok_t1a_cl = all(isapprox(a, b; atol = 1.0e-6) for (a, b) in zip(pmf_cl, ref_cl))

    # Negative control: buggy raw column sums fail conditioned chain-ladder identity.
    col_sums = [sum(skipmissing(mat[:, j])) for j in 1:4]
    raw_pmf = col_sums ./ sum(col_sums)
    err_raw = maximum(abs.(raw_pmf .- ref_cl))
    push!(
        out,
        Dict(
            "language" => "julia",
            "domain" => "nowcasting",
            "fixture" => "N1_stationary_overdispersed",
            "kind" => "negative_control",
            "passed" => err_raw > 0.1,
            "detail" => @sprintf("raw column-sum PMF rejected (max_err=%.3f)", err_raw),
        ),
    )

    # Stationary double-interval-censored Gamma(2.0, 2.5) truncated on [0, 14] (upper = 15.0).
    stat_ref = t1["tier1a_completeness"]["stationary_off_truth"]
    pc_stat = truncated(primary_censored(Gamma(2.0, 2.5), Uniform(0.0, 1.0)); upper = 15.0)
    pmf_stat = [cdf(pc_stat, d + 1.0) - cdf(pc_stat, Float64(d)) for d in 0:14]
    ok_t1a_stat = all(isapprox(a, b; atol = 1.0e-6) for (a, b) in zip(pmf_stat, Float64.(stat_ref["pmf_d0_to_D"])))

    # Tier 1b: observed triangle likelihood on N1.
    t1b = t1["tier1b_observed_triangle_likelihood"]
    n1_rows = _read_csv_rows(joinpath(base, "data", "N1_stationary_overdispersed.csv"))
    function eval_t1b(pt)
        pc = truncated(
            primary_censored(Gamma(Float64(pt["shape"]), Float64(pt["scale"])), Uniform(0.0, 1.0));
            upper = 15.0,
        )
        w = [cdf(pc, d + 1.0) - cdf(pc, Float64(d)) for d in 0:14]
        lam = Float64(pt["lambda_const"])
        phi = Float64(pt["phi_cell"])
        ll_p = 0.0
        ll_nb = 0.0
        for row in n1_rows
            d = parse(Int, row["delay"])
            c = parse(Int, row["count"])
            mu = max(lam * w[d + 1], 1.0e-12)
            ll_p += logpdf(Poisson(mu), c)
            ll_nb += logpdf(NegativeBinomial(phi, phi / (phi + mu)), c)
        end
        return ll_p, ll_nb
    end
    pts = Dict(string(p["name"]) => eval_t1b(p) for p in t1b["points"])
    ok_t1b = isapprox(pts["theta_a"][1] - pts["theta_b"][1], Float64(t1b["poisson_delta_ll_a_minus_b"]); rtol = 1.0e-4) &&
        isapprox(pts["theta_a"][1] - pts["theta_c"][1], Float64(t1b["poisson_delta_ll_a_minus_c"]); rtol = 1.0e-4) &&
        isapprox(pts["theta_a"][2] - pts["theta_b"][2], Float64(t1b["nb2_cellwise_delta_ll_a_minus_b"]); rtol = 1.0e-4) &&
        isapprox(pts["theta_a"][2] - pts["theta_c"][2], Float64(t1b["nb2_cellwise_delta_ll_a_minus_c"]); rtol = 1.0e-4)

    for fx in manifest["fixtures"]
        fid = string(fx["id"])
        D = Int(fx["max_delay_D"])
        rows = _read_csv_rows(joinpath(base, "data", string(fx["file"])))
        t2 = JSON.parse(read(joinpath(base, "reference", "tier2", "$fid.json"), String))
        crit = t2["tier2_pass_criteria"]

        # Build reporting triangle matrix (dates x delays 0..D).
        dates = sort(unique(r["reference_date"] for r in rows))
        date_idx = Dict(d => i for (i, d) in enumerate(dates))
        T = length(dates)
        tri = Matrix{Union{Missing, Float64}}(missing, T, D + 1)
        for r in rows
            tri[date_idx[r["reference_date"]], parse(Int, r["delay"]) + 1] = parse(Float64, r["count"])
        end

        # Evaluate completeness & relative bias on active dates.
        active_dates = String.(t2["active_dates"])
        true_active = Float64.(t2["held_out_completed_counts_active"])
        obs_active = Float64.(t2["observed_to_date_active"])
        comp_true = Float64.(t2["completeness_active"])

        pred_med = Float64[]
        comp_est = Float64[]
        if fid == "N2_report_day_of_week"
            # Report-date weekday effect: N2 dates are contiguous daily ISO dates starting
            # Monday 2024-01-01 (manifest convention), so mod1(i, 7) is ISO weekday 1..7.
            dows = [mod1(i, 7) for i in 1:T]
            F_by_dow = Dict{Int, Vector{Float64}}()
            for w in 1:7
                w_rows = findall(==(w), dows)
                _, F_w = _chain_ladder_pmf(tri[w_rows, :])
                F_by_dow[w] = F_w
            end
            for (ad, ob) in zip(active_dates, obs_active)
                ti = date_idx[ad]
                max_obs_d = min(D, T - ti)
                f_val = F_by_dow[dows[ti]][max_obs_d + 1]
                push!(comp_est, f_val)
                push!(pred_med, max(ob, ob / f_val))
            end

            # Negative control: naive unstratified chain-ladder ignoring weekend dip fails N2.
            _, F_naive = _chain_ladder_pmf(tri)
            pred_naive = [max(ob, ob / F_naive[min(D, T - date_idx[ad]) + 1]) for (ad, ob) in zip(active_dates, obs_active)]
            naive_bias = stat_mean((pred_naive .- true_active) ./ true_active)
            push!(
                out,
                Dict(
                    "language" => "julia",
                    "domain" => "nowcasting",
                    "fixture" => fid,
                    "kind" => "negative_control",
                    "passed" => abs(naive_bias) > Float64(crit["max_abs_rel_bias"]),
                    "detail" => @sprintf("unstratified weekday-blind CL rejected (rel_bias=%.3f)", naive_bias),
                ),
            )
        else
            # For N3 (time-varying delay), use recent 28-day window; for N1 use full triangle.
            fit_tri = fid == "N3_time_varying_delay" ? tri[max(1, T - 27):T, :] : tri
            _, F_hat = _chain_ladder_pmf(fit_tri)
            for (ad, ob) in zip(active_dates, obs_active)
                ti = date_idx[ad]
                max_obs_d = min(D, T - ti)
                f_val = F_hat[max_obs_d + 1]
                push!(comp_est, f_val)
                push!(pred_med, max(ob, ob / f_val))
            end
        end

        rel_bias = stat_mean((pred_med .- true_active) ./ true_active)
        mono_ok = all(pred_med .>= obs_active)
        passed = mono_ok && abs(rel_bias) <= Float64(crit["max_abs_rel_bias"])
        if fid == "N1_stationary_overdispersed"
            max_comp_err = maximum(abs.(comp_est .- comp_true))
            passed = passed && ok_t1a_cl && ok_t1a_stat && ok_t1b &&
                max_comp_err <= Float64(crit["max_abs_completeness_err"])
        end

        push!(
            out,
            Dict(
                "language" => "julia",
                "domain" => "nowcasting",
                "fixture" => fid,
                "kind" => "positive",
                "passed" => passed,
                "detail" => @sprintf("mono=%s rel_bias=%.3f (max=%.2f)", mono_ok, rel_bias, Float64(crit["max_abs_rel_bias"])),
            ),
        )
    end
    return out
end

const _E2_WIS_QUANTILES = Float64[0.05, 0.25, 0.5, 0.75, 0.95]

function _verify_forecast_eval_fixtures(root::AbstractString)
    base = joinpath(root, "skills", "forecast-evaluation", "assets", "fixtures")
    out = Vector{Dict{String, Any}}()

    # E0 unit kernel (Tier 1).
    e0_rows = _read_csv_rows(joinpath(base, "data", "E0_unit_kernel.csv"))
    e0_ref = JSON.parse(read(joinpath(base, "reference", "tier1", "E0_unit_kernel.json"), String))
    M = zeros(Float64, 4, 5)
    for r in e0_rows
        M[parse(Int, r["horizon"]), parse(Int, r["sample_id"])] = parse(Float64, r["prediction"])
    end
    e0_ok = true
    for cname in ("y_a", "y_b", "y_c")
        c = e0_ref["cases"][cname]
        obs = Float64.(c["obs"])
        crps_edf = stat_mean(crps(vec(M[h, :]), obs[h]) for h in 1:4)
        es_edf = es(M, obs)
        vs_p05 = vs(M, obs; p = 0.5)
        e0_ok = e0_ok &&
            isapprox(crps_edf, Float64(c["crps_edf_mean"]); atol = 1.0e-6, rtol = 1.0e-6) &&
            isapprox(es_edf, Float64(c["es_edf"]); atol = 1.0e-6, rtol = 1.0e-6) &&
            isapprox(vs_p05, Float64(c["vs_p05"]); atol = 1.0e-6, rtol = 1.0e-6)
    end
    push!(
        out,
        Dict(
            "language" => "julia",
            "domain" => "forecast-evaluation",
            "fixture" => "E0_unit_kernel",
            "kind" => "positive",
            "passed" => e0_ok,
            "detail" => "ScoringRules.jl exact CRPS, ES, VS(0.5) on y_a/y_b/y_c",
        ),
    )

    # E1 correlated trajectories and scale reversal.
    e1_obs_rows = _read_csv_rows(joinpath(base, "data", "E1_observations.csv"))
    e1_fc_rows = _read_csv_rows(joinpath(base, "data", "E1_forecasts.csv"))
    e1_ref = JSON.parse(read(joinpath(base, "reference", "tier2", "E1_correlated_trajectories_and_scale.json"), String))
    obs_by_task = Dict{Int, Vector{Float64}}()
    for r in e1_obs_rows
        tid = parse(Int, r["task_id"])
        h = parse(Int, r["horizon"])
        v = get!(obs_by_task, tid, zeros(Float64, 4))
        v[h] = parse(Float64, r["observed"])
    end
    fc_by_mt = Dict{Tuple{String, Int}, Matrix{Float64}}()
    for r in e1_fc_rows
        key = (r["model"], parse(Int, r["task_id"]))
        mat = get!(fc_by_mt, key, zeros(Float64, 4, 30))
        mat[parse(Int, r["horizon"]), parse(Int, r["sample_id"])] = parse(Float64, r["prediction"])
    end
    e1_ok = true
    for m in ("joint", "indep", "large_tuned")
        es_nat = stat_mean(es(fc_by_mt[(m, t)], obs_by_task[t]) for t in 1:20)
        es_log = stat_mean(es(log1p.(fc_by_mt[(m, t)]), log1p.(obs_by_task[t])) for t in 1:20)
        rm = e1_ref["models"][m]
        e1_ok = e1_ok &&
            isapprox(es_nat, Float64(rm["es_nat_edf"]); rtol = 1.0e-4, atol = 1.0e-4) &&
            isapprox(es_log, Float64(rm["es_log1p_edf"]); rtol = 1.0e-4, atol = 1.0e-4)
    end
    push!(
        out,
        Dict(
            "language" => "julia",
            "domain" => "forecast-evaluation",
            "fixture" => "E1_correlated_trajectories_and_scale",
            "kind" => "positive",
            "passed" => e1_ok,
            "detail" => "multivariate ES separation + natural vs log1p scale reversal",
        ),
    )

    # E2 collective relative WIS and missingness.
    e2_obs_rows = _read_csv_rows(joinpath(base, "data", "E2_observations.csv"))
    e2_fc_rows = _read_csv_rows(joinpath(base, "data", "E2_forecasts.csv"))
    e2_ref = JSON.parse(read(joinpath(base, "reference", "tier2", "E2_relative_scores_and_missingness.json"), String))
    e2_obs = Dict(parse(Int, r["target_id"]) => parse(Float64, r["observed"]) for r in e2_obs_rows)
    wis_by_model = Dict{String, Dict{Int, Float64}}()
    for r in e2_fc_rows
        tid = parse(Int, r["target_id"])
        y = e2_obs[tid]
        w = 2.0 * quantile_score(
            _E2_WIS_QUANTILES,
            [
                parse(Float64, r["q05"]),
                parse(Float64, r["q25"]),
                parse(Float64, r["q50"]),
                parse(Float64, r["q75"]),
                parse(Float64, r["q95"]),
            ],
            y,
        )
        d = get!(wis_by_model, r["model"], Dict{Int, Float64}())
        d[tid] = w
    end
    base_d = wis_by_model["baseline"]
    mb_d = wis_by_model["model_better"]
    mp_d = wis_by_model["model_partial"]
    rel_mb = stat_mean(values(mb_d)) / stat_mean(values(base_d))
    matched_ids = sort(collect(intersect(keys(mp_d), keys(base_d))))
    rel_mp_matched = stat_mean(mp_d[i] for i in matched_ids) / stat_mean(base_d[i] for i in matched_ids)
    buggy_pointwise = stat_mean(mb_d[i] / base_d[i] for i in keys(mb_d))
    e2_ok = isapprox(rel_mb, Float64(e2_ref["model_better_all_nat"]["collective_rel_score"]); rtol = 1.0e-4) &&
        isapprox(rel_mp_matched, Float64(e2_ref["model_partial_matched_nat"]["collective_rel_score"]); rtol = 1.0e-4)
    push!(
        out,
        Dict(
            "language" => "julia",
            "domain" => "forecast-evaluation",
            "fixture" => "E2_relative_scores_and_missingness",
            "kind" => "positive",
            "passed" => e2_ok,
            "detail" => @sprintf("collective rel WIS=%.4f, matched partial=%.4f", rel_mb, rel_mp_matched),
        ),
    )
    push!(
        out,
        Dict(
            "language" => "julia",
            "domain" => "forecast-evaluation",
            "fixture" => "E2_relative_scores_and_missingness",
            "kind" => "negative_control",
            "passed" => buggy_pointwise > 1.0 && rel_mb < 1.0,
            "detail" => @sprintf("buggy pointwise ratio=%.3f > 1 caught vs collective=%.3f", buggy_pointwise, rel_mb),
        ),
    )

    # E3 calibration and prospective vintage discipline.
    e3_obs_rows = _read_csv_rows(joinpath(base, "data", "E3_observations.csv"))
    e3_vin_rows = _read_csv_rows(joinpath(base, "data", "E3_vintages.csv"))
    e3_fc_rows = _read_csv_rows(joinpath(base, "data", "E3_forecasts.csv"))
    e3_ref = JSON.parse(read(joinpath(base, "reference", "tier2", "E3_calibration_and_vintage_discipline.json"), String))
    leaked_count = count(r -> r["model"] == "leaked" && r["data_vintage_used"] > r["origin_date"], e3_vin_rows)
    obs_mat = Dict(parse(Int, r["target_id"]) => parse(Float64, r["observed_matured"]) for r in e3_obs_rows)
    fc_e3 = Dict{Tuple{String, Int}, Vector{Float64}}()
    for r in e3_fc_rows
        v = get!(fc_e3, (r["model"], parse(Int, r["target_id"])), Float64[])
        push!(v, parse(Float64, r["prediction"]))
    end
    cal_crps = stat_mean(crps(fc_e3[("calibrated", t)], obs_mat[t]) for t in 1:64)
    ovc_crps = stat_mean(crps(fc_e3[("overconfident", t)], obs_mat[t]) for t in 1:64)
    e3_ok = leaked_count == 64 &&
        isapprox(cal_crps, Float64(e3_ref["matured_truth"]["calibrated"]["crps_edf"]); rtol = 1.0e-4) &&
        isapprox(ovc_crps, Float64(e3_ref["matured_truth"]["overconfident"]["crps_edf"]); rtol = 1.0e-4) &&
        cal_crps < ovc_crps
    push!(
        out,
        Dict(
            "language" => "julia",
            "domain" => "forecast-evaluation",
            "fixture" => "E3_calibration_and_vintage_discipline",
            "kind" => "positive",
            "passed" => e3_ok,
            "detail" => @sprintf("calibrated CRPS=%.3f < overconfident=%.3f; leaked=%d/64 flagged", cal_crps, ovc_crps, leaked_count),
        ),
    )

    # E4 propriety and improper-metric negative controls.
    e4_obs_rows = _read_csv_rows(joinpath(base, "data", "E4_observations.csv"))
    e4_fc_rows = _read_csv_rows(joinpath(base, "data", "E4_forecasts.csv"))
    e4_ref = JSON.parse(read(joinpath(base, "reference", "tier2", "E4_propriety.json"), String))
    e4_obs = Dict{Int, Vector{Float64}}()
    for r in e4_obs_rows
        tid = parse(Int, r["task_id"])
        h = parse(Int, r["horizon"])
        v = get!(e4_obs, tid, zeros(Float64, 3))
        v[h] = parse(Float64, r["observed"])
    end
    e4_fc = Dict{Tuple{String, Int}, Matrix{Float64}}()
    for r in e4_fc_rows
        key = (r["model"], parse(Int, r["task_id"]))
        mat = get!(e4_fc, key, zeros(Float64, 3, 30))
        mat[parse(Int, r["horizon"]), parse(Int, r["sample_id"])] = parse(Float64, r["prediction"])
    end
    e4_models = ("true_P", "shifted", "underdispersed", "overdispersed", "point_median", "corr_broken")
    e4_scores = Dict{String, NamedTuple}()
    e4_ok = true
    for m in e4_models
        crps_v = Float64[]
        wis_v = Float64[]
        es_v = Float64[]
        vs_v = Float64[]
        mae_v = Float64[]
        draw_mae_v = Float64[]
        cov90_v = Float64[]
        for tid in 1:28
            X = e4_fc[(m, tid)]
            y = e4_obs[tid]
            for h in 1:3
                xh = vec(X[h, :])
                yh = y[h]
                push!(crps_v, crps(xh, yh))
                qh = Float64[stat_quantile(xh, p) for p in _E2_WIS_QUANTILES]
                push!(wis_v, 2.0 * quantile_score(_E2_WIS_QUANTILES, qh, yh))
                push!(mae_v, abs(qh[3] - yh))
                push!(draw_mae_v, stat_mean(abs(x - yh) for x in xh))
                push!(cov90_v, (qh[1] <= yh <= qh[5]) ? 1.0 : 0.0)
            end
            push!(es_v, es(X, y))
            push!(vs_v, vs(X, y; p = 0.5))
        end
        sc = (
            crps_edf = stat_mean(crps_v),
            wis_q5 = stat_mean(wis_v),
            es_edf = stat_mean(es_v),
            vs_p05 = stat_mean(vs_v),
            mae_median = stat_mean(mae_v),
            mean_draw_mae = stat_mean(draw_mae_v),
            coverage_90_type7 = stat_mean(cov90_v),
        )
        e4_scores[m] = sc
        rm = e4_ref["models"][m]
        e4_ok = e4_ok &&
            isapprox(sc.crps_edf, Float64(rm["crps_edf"]); rtol = 1.0e-4, atol = 1.0e-4) &&
            isapprox(sc.wis_q5, Float64(rm["wis_q5"]); rtol = 1.0e-4, atol = 1.0e-4) &&
            isapprox(sc.es_edf, Float64(rm["es_edf"]); rtol = 1.0e-4, atol = 1.0e-4) &&
            isapprox(sc.vs_p05, Float64(rm["vs_p05"]); rtol = 1.0e-4, atol = 1.0e-4) &&
            isapprox(sc.mae_median, Float64(rm["mae_median"]); rtol = 1.0e-4, atol = 1.0e-4) &&
            isapprox(sc.mean_draw_mae, Float64(rm["mean_draw_mae"]); rtol = 1.0e-4, atol = 1.0e-4) &&
            isapprox(sc.coverage_90_type7, Float64(rm["coverage_90_type7"]); rtol = 1.0e-4, atol = 1.0e-4)
    end
    tp4 = e4_scores["true_P"]
    for c in ("shifted", "underdispersed", "overdispersed", "point_median")
        sc = e4_scores[c]
        e4_ok = e4_ok && tp4.crps_edf < sc.crps_edf && tp4.wis_q5 < sc.wis_q5
    end
    for c in ("shifted", "underdispersed", "overdispersed", "point_median", "corr_broken")
        sc = e4_scores[c]
        e4_ok = e4_ok && tp4.es_edf < sc.es_edf && tp4.vs_p05 < sc.vs_p05
    end
    push!(
        out,
        Dict(
            "language" => "julia",
            "domain" => "forecast-evaluation",
            "fixture" => "E4_propriety",
            "kind" => "positive",
            "passed" => e4_ok,
            "detail" => @sprintf("true_P wins CRPS=%.3f WIS=%.3f ES=%.3f VS=%.3f", tp4.crps_edf, tp4.wis_q5, tp4.es_edf, tp4.vs_p05),
        ),
    )
    pm4 = e4_scores["point_median"]
    ov4 = e4_scores["overdispersed"]
    push!(
        out,
        Dict(
            "language" => "julia",
            "domain" => "forecast-evaluation",
            "fixture" => "E4_propriety",
            "kind" => "negative_control",
            "passed" => pm4.mean_draw_mae < 0.85 * tp4.mean_draw_mae && ov4.coverage_90_type7 > tp4.coverage_90_type7,
            "detail" => @sprintf(
                "improper draw MAE favours point_median (%.3f < %.3f); coverage_90 favours overdispersed (%.3f > %.3f)",
                pm4.mean_draw_mae, tp4.mean_draw_mae, ov4.coverage_90_type7, tp4.coverage_90_type7
            ),
        ),
    )

    return out
end

function run_julia_suite(root::AbstractString = normpath(joinpath(@__DIR__, "..", "..", "..")))
    results = Vector{Dict{String, Any}}()
    append!(results, _verify_delay_fixtures(root))
    append!(results, _verify_rt_fixtures(root))
    append!(results, _verify_nowcasting_fixtures(root))
    append!(results, _verify_forecast_eval_fixtures(root))
    return results
end

if abspath(PROGRAM_FILE) == @__FILE__
    root = isempty(ARGS) ? normpath(joinpath(@__DIR__, "..", "..", "..")) : ARGS[1]
    res = run_julia_suite(root)
    println(JSON.json(res))
    all(r -> r["passed"] === true, res) || exit(1)
end
