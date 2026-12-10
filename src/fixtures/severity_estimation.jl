"""
    SeverityEstimationFixtures

Deterministic fixture generator module for the `severity-estimation` skill
canonical static fixtures (`S1`–`S3`).
"""
module SeverityEstimationFixtures

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION, write_sha256sums
using CensoredDistributions: primary_censored
using Distributions: Gamma, Poisson, Uniform, ccdf, cdf, logpdf, mean, std,
    truncated
using JSON: JSON
using Optim: Optim, LBFGS, optimize
using Printf: @sprintf
using Random: MersenneTwister

const _SEED = 2026

function _sorted_json_string(val, indent::Int = 0)::String
    pad = repeat("  ", indent)
    pad_next = repeat("  ", indent + 1)
    if val isa AbstractDict
        ks = sort(collect(keys(val)); by = string)
        isempty(ks) && return "{}"
        parts = String[]
        for k in ks
            push!(
                parts,
                "$(pad_next)$(JSON.json(string(k))): $(_sorted_json_string(val[k], indent + 1))",
            )
        end
        return "{\n" * join(parts, ",\n") * "\n$(pad)}"
    elseif val isa AbstractVector
        isempty(val) && return "[]"
        if all(x -> !(x isa AbstractDict || x isa AbstractVector), val)
            return "[" * join((_sorted_json_string(x, 0) for x in val), ", ") * "]"
        end
        parts = String["$(pad_next)$(_sorted_json_string(x, indent + 1))" for x in val]
        return "[\n" * join(parts, ",\n") * "\n$(pad)]"
    elseif val isa Float64
        return isfinite(val) ? @sprintf("%.10g", val) : "null"
    else
        return JSON.json(val)
    end
end

function _write_json(path::AbstractString, obj)
    payload = if obj isa AbstractDict && !haskey(obj, "fixture_schema_version")
        merged = Dict{String, Any}(string(k) => v for (k, v) in obj)
        merged["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
        merged
    else
        obj
    end
    open(path, "w") do io
        write(io, _sorted_json_string(payload, 0))
        write(io, "\n")
    end
    return path
end

function _dic_gamma_pmf(shape::Float64, scale::Float64, max_lag::Int)::Vector{Float64}
    pc = truncated(
        primary_censored(Gamma(shape, scale), Uniform(0.0, 1.0));
        upper = Float64(max_lag + 1),
    )
    pmf = Float64[cdf(pc, Float64(d + 1)) - cdf(pc, Float64(d)) for d in 0:max_lag]
    return pmf ./ sum(pmf)
end

function _convolve_resolved(cases::Vector{Int}, pmf_lag0::Vector{Float64})::Vector{Float64}
    T = length(cases)
    L = length(pmf_lag0)
    u = zeros(Float64, T)
    for t in 1:T
        s = 0.0
        for d in 0:min(t - 1, L - 1)
            s += pmf_lag0[d + 1] * cases[t - d]
        end
        u[t] = s
    end
    return u
end

function _poisson_cfr_ll(deaths::Vector{Int}, u::Vector{Float64}, cfr::Float64)::Float64
    ll = 0.0
    for (dt, ut) in zip(deaths, u)
        mu = max(cfr * ut, 1.0e-12)
        ll += logpdf(Poisson(mu), dt)
    end
    return ll
end

function _generate_s1(rng::MersenneTwister, data_dir::String, t1_dir::String, t2_dir::String)
    T = 45
    max_lag = 28
    pmf = _dic_gamma_pmf(4.0, 3.0, max_lag)
    true_cfr = 0.08
    cases = Int[round(Int, 20.0 * exp(0.14 * (t - 1))) for t in 1:T]
    u = _convolve_resolved(cases, pmf)
    deaths = Int[rand(rng, Poisson(max(true_cfr * ut, 1.0e-12))) for ut in u]

    csv_path = joinpath(data_dir, "S1_growing_outbreak_aggregate.csv")
    open(csv_path, "w") do io
        println(io, "day,cases,deaths")
        for t in 1:T
            println(io, "$t,$(cases[t]),$(deaths[t])")
        end
    end

    # Tier 1: off-truth points and Nishiura u_t convolution check.
    theta_a, theta_b, theta_c = 0.05, 0.12, 0.02
    lla = _poisson_cfr_ll(deaths, u, theta_a)
    llb = _poisson_cfr_ll(deaths, u, theta_b)
    llc = _poisson_cfr_ll(deaths, u, theta_c)
    sample_days = [1, 15, 30, 45]

    t1 = Dict{String, Any}(
        "fixture_id" => "S1_growing_outbreak_aggregate",
        "tier" => 1,
        "contains_truth" => false,
        "likelihood_convention" => "Daily Poisson deaths D_t ~ Poisson(p * u_t) where u_t = sum_{d=0}^{min(t-1,D)} f_d * C_{t-d} (Nishiura et al. 2009).",
        "sample_days" => sample_days,
        "u_t_sample" => Float64[u[d] for d in sample_days],
        "cumulative_u_T" => sum(u),
        "eval_points" => Dict(
            "theta_a" => Dict("cfr" => theta_a),
            "theta_b" => Dict("cfr" => theta_b),
            "theta_c" => Dict("cfr" => theta_c),
        ),
        "dataset_loglik" => Dict(
            "ll_a" => lla,
            "ll_b" => llb,
            "ll_c" => llc,
            "delta_ll_a_minus_b" => lla - llb,
            "delta_ll_a_minus_c" => lla - llc,
        ),
        "tolerances" => Dict("delta_ll_rtol" => 1.0e-4, "u_t_rtol" => 1.0e-6),
    )
    _write_json(joinpath(t1_dir, "S1_growing_outbreak_aggregate.json"), t1)

    # Tier 2: reference delay-adjusted MLE vs naive cumulative D(T)/C(T).
    total_d = sum(deaths)
    total_c = sum(cases)
    total_u = sum(u)
    p_hat = total_d / total_u
    se_hat = sqrt(p_hat * (1.0 - p_hat) / total_u)
    p_naive = total_d / total_c
    z_naive = (p_naive - p_hat) / se_hat

    t2 = Dict{String, Any}(
        "fixture_id" => "S1_growing_outbreak_aggregate",
        "tier" => 2,
        "true_cfr" => true_cfr,
        "reference_mle" => Dict(
            "cfr" => p_hat,
            "se" => se_hat,
            "ci95" => [p_hat - 1.959964 * se_hat, p_hat + 1.959964 * se_hat],
            "total_deaths" => total_d,
            "total_cases" => total_c,
            "total_resolved_expected_u" => total_u,
        ),
        "pass_criteria" => Dict(
            "cfr_max_abs_z_vs_ref_mle" => 1.5,
            "ci95_covers_true_cfr" => true,
            "max_ci95_width_ratio" => 3.0,
        ),
        "negative_controls" => Dict(
            "naive_cumulative_D_over_C" => Dict(
                "cfr" => p_naive,
                "z_vs_ref_mle" => z_naive,
                "diagnosis" => "Dividing cumulative deaths by cumulative cases during exponential growth severely underestimates true CFR due to onset-to-death right censoring.",
            ),
        ),
    )
    _write_json(joinpath(t2_dir, "S1_growing_outbreak_aggregate.json"), t2)

    return Dict{String, Any}(
        "id" => "S1_growing_outbreak_aggregate",
        "file" => "data/S1_growing_outbreak_aggregate.csv",
        "tier1_reference" => "reference/tier1/S1_growing_outbreak_aggregate.json",
        "tier2_reference" => "reference/tier2/S1_growing_outbreak_aggregate.json",
        "trigger" => "mandatory_aggregate_baseline",
        "data_type" => "aggregate_daily_series",
        "T" => T,
        "onset_to_death_pmf_lag0" => pmf,
        "onset_to_death_max_lag" => max_lag,
        "observable_regime" => "Growing outbreak aggregate daily cases and deaths with known 0-indexed onset-to-death delay PMF.",
    )
end

struct _S2Row
    onset::Float64
    outcome::Int # 1 = death, 2 = recovered, 0 = censored
    delay::Float64 # observed delay if resolved, else obs_cutoff - onset
end

function _s2_mixture_ll(
        rows::Vector{_S2Row},
        cfr::Float64,
        k_d::Float64,
        s_d::Float64,
        k_r::Float64,
        s_r::Float64,
    )::Float64
    d_death = Gamma(k_d, s_d)
    d_rec = Gamma(k_r, s_r)
    lp = log(cfr)
    l1mp = log(1.0 - cfr)
    ll = 0.0
    for r in rows
        if r.outcome == 1
            ll += lp + logpdf(d_death, r.delay)
        elseif r.outcome == 2
            ll += l1mp + logpdf(d_rec, r.delay)
        else
            surv = cfr * ccdf(d_death, r.delay) + (1.0 - cfr) * ccdf(d_rec, r.delay)
            ll += log(max(surv, 1.0e-300))
        end
    end
    return ll
end

function _numerical_hessian(f, x::Vector{Float64}; eps::Float64 = 1.0e-4)::Matrix{Float64}
    n = length(x)
    H = zeros(Float64, n, n)
    for i in 1:n
        ei = zeros(Float64, n)
        ei[i] = eps
        H[i, i] = (f(x .+ ei) - 2.0 * f(x) + f(x .- ei)) / (eps^2)
        for j in (i + 1):n
            ej = zeros(Float64, n)
            ej[j] = eps
            v = (f(x .+ ei .+ ej) - f(x .+ ei .- ej) - f(x .- ei .+ ej) + f(x .- ei .- ej)) / (4.0 * eps^2)
            H[i, j] = v
            H[j, i] = v
        end
    end
    return H
end

function _aalen_johansen_cif(rows::Vector{_S2Row})::Float64
    # Discrete-time / event-time Aalen-Johansen cumulative incidence for cause 1 (death).
    times = sort(unique(r.delay for r in rows if r.outcome != 0))
    S = 1.0
    cif_death = 0.0
    for t in times
        at_risk = count(r -> r.delay >= t - 1.0e-12, rows)
        at_risk == 0 && break
        d1 = count(r -> r.outcome == 1 && abs(r.delay - t) <= 1.0e-12, rows)
        d2 = count(r -> r.outcome == 2 && abs(r.delay - t) <= 1.0e-12, rows)
        cif_death += S * (d1 / at_risk)
        S *= 1.0 - (d1 + d2) / at_risk
    end
    return cif_death
end

function _generate_s2(rng::MersenneTwister, data_dir::String, t1_dir::String, t2_dir::String)
    N = 1000
    obs_cutoff = 28.0
    true_cfr = 0.15
    d_death_true = Gamma(3.5, 2.0) # mean 7.0d
    d_rec_true = Gamma(4.5, 3.5) # mean 15.75d

    # Growing outbreak onset distribution on [0, 27] with r = 0.12/day.
    day_weights = Float64[exp(0.12 * d) for d in 0:27]
    day_cdf = cumsum(day_weights) ./ sum(day_weights)

    rows = Vector{_S2Row}(undef, N)
    csv_path = joinpath(data_dir, "S2_competing_risks_linelist.csv")
    open(csv_path, "w") do io
        println(io, "id,onset_day,outcome,outcome_day,obs_cutoff")
        for i in 1:N
            u_day = rand(rng)
            day_idx = something(findfirst(>=(u_day), day_cdf), 28) - 1
            onset = round(Float64(day_idx) + rand(rng); digits = 4)
            is_death = rand(rng) < true_cfr
            delay_raw = max(round(rand(rng, is_death ? d_death_true : d_rec_true); digits = 4), 0.05)
            outcome_t = round(onset + delay_raw; digits = 4)
            if outcome_t <= obs_cutoff
                oc = is_death ? 1 : 2
                oc_str = is_death ? "death" : "recovered"
                rows[i] = _S2Row(onset, oc, round(outcome_t - onset; digits = 4))
                println(
                    io,
                    @sprintf("%d,%.4f,%s,%.4f,%.1f", i, onset, oc_str, outcome_t, obs_cutoff),
                )
            else
                rows[i] = _S2Row(onset, 0, round(obs_cutoff - onset; digits = 4))
                println(
                    io,
                    @sprintf("%d,%.4f,censored,,%.1f", i, onset, obs_cutoff),
                )
            end
        end
    end

    # Tier 1: off-truth mixture-cure log-likelihood checks.
    lla = _s2_mixture_ll(rows, 0.1, 3.0, 2.5, 4.0, 3.0)
    llb = _s2_mixture_ll(rows, 0.25, 2.5, 3.0, 3.5, 4.0)
    llc = _s2_mixture_ll(rows, 0.05, 4.0, 2.0, 5.0, 3.0)

    t1 = Dict{String, Any}(
        "fixture_id" => "S2_competing_risks_linelist",
        "tier" => 1,
        "contains_truth" => false,
        "likelihood_convention" => "Primary-ascertained competing-risks mixture-cure likelihood: death log(p)+log f_D(t), recovery log(1-p)+log f_R(t), right-censored log(p*S_D(c)+(1-p)*S_R(c)) (Ghani et al. 2005).",
        "eval_points" => Dict(
            "theta_a" => Dict("cfr" => 0.1, "death_shape" => 3.0, "death_scale" => 2.5, "rec_shape" => 4.0, "rec_scale" => 3.0),
            "theta_b" => Dict("cfr" => 0.25, "death_shape" => 2.5, "death_scale" => 3.0, "rec_shape" => 3.5, "rec_scale" => 4.0),
            "theta_c" => Dict("cfr" => 0.05, "death_shape" => 4.0, "death_scale" => 2.0, "rec_shape" => 5.0, "rec_scale" => 3.0),
        ),
        "dataset_loglik" => Dict(
            "ll_a" => lla,
            "ll_b" => llb,
            "ll_c" => llc,
            "delta_ll_a_minus_b" => lla - llb,
            "delta_ll_a_minus_c" => lla - llc,
        ),
        "tolerances" => Dict("delta_ll_rtol" => 1.0e-4, "delta_ll_atol" => 1.0e-3),
    )
    _write_json(joinpath(t1_dir, "S2_competing_risks_linelist.json"), t1)

    # Tier 2: joint mixture-cure MLE + delta-method SE + Aalen-Johansen + negative controls.
    sigmoid(z) = 1.0 / (1.0 + exp(-z))
    nll(par) = -_s2_mixture_ll(rows, sigmoid(par[1]), exp(par[2]), exp(par[3]), exp(par[4]), exp(par[5]))
    init = [log(0.15 / 0.85), log(3.5), log(2.0), log(4.5), log(3.5)]
    res = optimize(nll, init, LBFGS())
    opt = Optim.minimizer(res)
    p_hat = sigmoid(opt[1])
    cov_mat = inv(_numerical_hessian(nll, opt))
    se_logit = sqrt(max(cov_mat[1, 1], 1.0e-12))
    se_p = se_logit * p_hat * (1.0 - p_hat)

    n_death = count(r -> r.outcome == 1, rows)
    n_rec = count(r -> r.outcome == 2, rows)
    n_cens = count(r -> r.outcome == 0, rows)
    p_resolved = n_death / (n_death + n_rec)
    p_cum = n_death / N
    aj_cif = _aalen_johansen_cif(rows)

    t2 = Dict{String, Any}(
        "fixture_id" => "S2_competing_risks_linelist",
        "tier" => 2,
        "true_params" => Dict(
            "cfr" => true_cfr,
            "death_mean" => mean(d_death_true),
            "death_sd" => std(d_death_true),
            "recovery_mean" => mean(d_rec_true),
            "recovery_sd" => std(d_rec_true),
        ),
        "outcome_counts" => Dict("death" => n_death, "recovered" => n_rec, "censored" => n_cens),
        "reference_mle" => Dict(
            "cfr" => p_hat,
            "se" => se_p,
            "ci95" => [sigmoid(opt[1] - 1.959964 * se_logit), sigmoid(opt[1] + 1.959964 * se_logit)],
            "death_mean" => exp(opt[2]) * exp(opt[3]),
            "recovery_mean" => exp(opt[4]) * exp(opt[5]),
            "loglik" => -nll(opt),
        ),
        "nonparametric_aalen_johansen_cif" => aj_cif,
        "pass_criteria" => Dict(
            "cfr_max_abs_z_vs_ref_mle" => 1.5,
            "ci95_covers_true_cfr" => true,
            "max_ci95_width_ratio" => 3.0,
        ),
        "negative_controls" => Dict(
            "naive_resolved_D_over_D_plus_R" => Dict(
                "cfr" => p_resolved,
                "z_vs_ref_mle" => (p_resolved - p_hat) / se_p,
                "diagnosis" => "Resolved-outcome D/(D+R) biases strongly upward because onset-to-death (7d) is shorter than onset-to-recovery (15.75d) (Ghani et al. 2005).",
            ),
            "naive_cumulative_D_over_N" => Dict(
                "cfr" => p_cum,
                "z_vs_ref_mle" => (p_cum - p_hat) / se_p,
                "diagnosis" => "Cumulative D/N treats right-censored patients as survivors and severely underestimates CFR.",
            ),
        ),
    )
    _write_json(joinpath(t2_dir, "S2_competing_risks_linelist.json"), t2)

    return Dict{String, Any}(
        "id" => "S2_competing_risks_linelist",
        "file" => "data/S2_competing_risks_linelist.csv",
        "tier1_reference" => "reference/tier1/S2_competing_risks_linelist.json",
        "tier2_reference" => "reference/tier2/S2_competing_risks_linelist.json",
        "trigger" => "linelist_competing_outcomes_right_censored",
        "data_type" => "primary_ascertained_linelist",
        "n_records" => N,
        "obs_cutoff" => obs_cutoff,
        "observable_regime" => "Primary-ascertained outbreak linelist with competing death versus recovery outcomes and right censoring at cutoff T=25.",
    )
end

function _generate_s3(rng::MersenneTwister, data_dir::String, t1_dir::String, t2_dir::String)
    T = 40
    max_lag = 25
    pmf = _dic_gamma_pmf(4.0, 2.5, max_lag)
    strata = ["0-19", "20-49", "50-69", "70+"]
    true_cfrs = [0.004, 0.015, 0.06, 0.22]
    shares = [0.25, 0.42, 0.22, 0.11]

    cases_by_g = Dict{String, Vector{Int}}()
    u_by_g = Dict{String, Vector{Float64}}()
    deaths_by_g = Dict{String, Vector{Int}}()

    for (g, cfr, sh) in zip(strata, true_cfrs, shares)
        cvec = Int[max(1, round(Int, sh * 40.0 * exp(0.1 * (t - 1)))) for t in 1:T]
        uvec = _convolve_resolved(cvec, pmf)
        dvec = Int[rand(rng, Poisson(max(cfr * ut, 1.0e-12))) for ut in uvec]
        cases_by_g[g] = cvec
        u_by_g[g] = uvec
        deaths_by_g[g] = dvec
    end

    csv_path = joinpath(data_dir, "S3_age_stratified_sparse.csv")
    open(csv_path, "w") do io
        println(io, "day,age_group,cases,deaths")
        for t in 1:T, g in strata
            println(io, "$t,$g,$(cases_by_g[g][t]),$(deaths_by_g[g][t])")
        end
    end

    # Tier 1: stratified Poisson log-likelihood at three off-truth age vectors.
    eval_ll(v) = sum(_poisson_cfr_ll(deaths_by_g[g], u_by_g[g], p) for (g, p) in zip(strata, v))
    va = [0.005, 0.02, 0.08, 0.2]
    vb = [0.01, 0.03, 0.1, 0.15]
    vc = [0.002, 0.01, 0.04, 0.3]
    lla, llb, llc = eval_ll(va), eval_ll(vb), eval_ll(vc)

    t1 = Dict{String, Any}(
        "fixture_id" => "S3_age_stratified_sparse",
        "tier" => 1,
        "contains_truth" => false,
        "likelihood_convention" => "Stratified Poisson convolution D_{t,g} ~ Poisson(p_g * u_{t,g}) across age strata g (Reich et al. 2012; Verity et al. 2020).",
        "strata" => strata,
        "eval_points" => Dict(
            "theta_a" => Dict(g => p for (g, p) in zip(strata, va)),
            "theta_b" => Dict(g => p for (g, p) in zip(strata, vb)),
            "theta_c" => Dict(g => p for (g, p) in zip(strata, vc)),
        ),
        "dataset_loglik" => Dict(
            "ll_a" => lla,
            "ll_b" => llb,
            "ll_c" => llc,
            "delta_ll_a_minus_b" => lla - llb,
            "delta_ll_a_minus_c" => lla - llc,
        ),
        "relative_cfr_invariance_note" => "Scaling all observed cases by a constant ascertainment factor alpha leaves relative CFR ratios p_g / p_ref invariant (Reich et al. 2012).",
        "tolerances" => Dict("delta_ll_rtol" => 1.0e-4),
    )
    _write_json(joinpath(t1_dir, "S3_age_stratified_sparse.json"), t1)

    # Tier 2: stratum delay-adjusted MLEs, relative CFRs vs 20-49, and negative controls.
    ref_by_stratum = Dict{String, Any}()
    for (g, tc) in zip(strata, true_cfrs)
        td = sum(deaths_by_g[g])
        tu = sum(u_by_g[g])
        ph = td / tu
        se = sqrt(max(ph * (1.0 - ph), 1.0e-9) / tu)
        ref_by_stratum[g] = Dict(
            "true_cfr" => tc,
            "cfr_mle" => ph,
            "se" => se,
            "ci95" => [max(0.0, ph - 1.959964 * se), min(1.0, ph + 1.959964 * se)],
            "total_deaths" => td,
            "total_cases" => sum(cases_by_g[g]),
            "total_resolved_expected_u" => tu,
        )
    end
    ref_20_49 = Float64(ref_by_stratum["20-49"]["cfr_mle"])
    rel_cfr = Dict(g => Float64(ref_by_stratum[g]["cfr_mle"]) / ref_20_49 for g in strata)

    # Negative controls: pooled estimate ignoring age + unadjusted 70+ D/C.
    all_d = sum(sum(deaths_by_g[g]) for g in strata)
    all_u = sum(sum(u_by_g[g]) for g in strata)
    pooled_cfr = all_d / all_u
    max_pooled_err = maximum(abs(pooled_cfr - tc) for tc in true_cfrs)

    d70 = sum(deaths_by_g["70+"])
    c70 = sum(cases_by_g["70+"])
    naive_70 = d70 / c70
    z_naive_70 = (naive_70 - Float64(ref_by_stratum["70+"]["cfr_mle"])) / Float64(ref_by_stratum["70+"]["se"])

    t2 = Dict{String, Any}(
        "fixture_id" => "S3_age_stratified_sparse",
        "tier" => 2,
        "strata" => strata,
        "reference_by_stratum" => ref_by_stratum,
        "relative_cfr_vs_20_49" => rel_cfr,
        "pass_criteria" => Dict(
            "stratum_max_abs_z_vs_ref_mle" => 1.8,
            "monotone_age_gradient" => "cfr(0-19) < cfr(20-49) < cfr(50-69) < cfr(70+)",
            "relative_cfr_70_plus_min" => 8.0,
        ),
        "negative_controls" => Dict(
            "pooled_ignores_age" => Dict(
                "pooled_cfr" => pooled_cfr,
                "max_abs_err_vs_true" => max_pooled_err,
                "diagnosis" => "Pooling across age groups hides the >10x severity gradient across strata.",
            ),
            "naive_unadjusted_70_plus" => Dict(
                "cfr" => naive_70,
                "z_vs_ref_mle" => z_naive_70,
                "diagnosis" => "Unadjusted D/C on the 70+ stratum severely underestimates elderly CFR during growth.",
            ),
        ),
    )
    _write_json(joinpath(t2_dir, "S3_age_stratified_sparse.json"), t2)

    return Dict{String, Any}(
        "id" => "S3_age_stratified_sparse",
        "file" => "data/S3_age_stratified_sparse.csv",
        "tier1_reference" => "reference/tier1/S3_age_stratified_sparse.json",
        "tier2_reference" => "reference/tier2/S3_age_stratified_sparse.json",
        "trigger" => "age_or_risk_stratified_severity",
        "data_type" => "stratified_aggregate_series",
        "T" => T,
        "strata" => strata,
        "onset_to_death_pmf_lag0" => pmf,
        "onset_to_death_max_lag" => max_lag,
        "observable_regime" => "Age-stratified growing outbreak cases and deaths across four strata with sparse younger-age deaths.",
    )
end

"""
    generate_severity_estimation_fixtures(fixtures_dir::AbstractString; seed_salt = 0) -> String

Deterministically generate the static canonical CSV/JSON fixtures (`S1`–`S3`),
Tier 1/Tier 2 reference files, and `SHA256SUMS` manifest for the
`severity-estimation` skill under `fixtures_dir`.

# Arguments
- `fixtures_dir::AbstractString`: Target fixture directory (typically `skills/severity-estimation/assets/fixtures`).
- `seed_salt::Int = 0`: Optional integer offset added to the scenario seed for release seed rotation.

# Returns
- `String`: Path to the generated `SHA256SUMS` file.

# Examples
```julia
mktempdir() do dir
    sums = EpiAwareSkills.SeverityEstimationFixtures.generate_severity_estimation_fixtures(dir)
    isfile(sums)
end
```
"""
function generate_severity_estimation_fixtures(
        fixtures_dir::AbstractString;
        seed_salt::Int = 0,
    )::String
    data_dir = joinpath(fixtures_dir, "data")
    t1_dir = joinpath(fixtures_dir, "reference", "tier1")
    t2_dir = joinpath(fixtures_dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(t1_dir)
    mkpath(t2_dir)

    eff_seed = _SEED + seed_salt
    rng = MersenneTwister(eff_seed)
    fx1 = _generate_s1(rng, data_dir, t1_dir, t2_dir)
    fx2 = _generate_s2(rng, data_dir, t1_dir, t2_dir)
    fx3 = _generate_s3(rng, data_dir, t1_dir, t2_dir)

    manifest = Dict{String, Any}(
        "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
        "schema_version" => "1.0",
        "seed" => eff_seed,
        "conventions" => Dict(
            "onset_to_death_pmf_lag0" => "0-indexed discrete delay PMF on lags 0..D summing to 1.0.",
            "s2_outcome_coding" => "outcome in {death, recovered, censored}; outcome_day blank when censored at obs_cutoff.",
        ),
        "fixtures" => Any[fx1, fx2, fx3],
    )
    _write_json(joinpath(data_dir, "manifest.json"), manifest)
    return write_sha256sums(fixtures_dir)
end

function _json_approx_equal(a, b; rtol::Float64 = 1.0e-8, atol::Float64 = 1.0e-10)::Bool
    if a isa AbstractDict && b isa AbstractDict
        Set(string.(keys(a))) == Set(string.(keys(b))) || return false
        for k in keys(a)
            _json_approx_equal(a[k], b[string(k)]; rtol = rtol, atol = atol) || return false
        end
        return true
    elseif a isa AbstractVector && b isa AbstractVector
        length(a) == length(b) || return false
        return all(_json_approx_equal(x, y; rtol = rtol, atol = atol) for (x, y) in zip(a, b))
    elseif a isa Bool || b isa Bool
        return a === b
    elseif a isa Integer && b isa Integer
        return a == b
    elseif a isa Real && b isa Real
        return isapprox(Float64(a), Float64(b); rtol = rtol, atol = atol)
    else
        return a == b
    end
end

function _s2_tier2_json_approx_equal(a, b)::Bool
    (a isa AbstractDict && b isa AbstractDict) || return false
    Set(string.(keys(a))) == Set(string.(keys(b))) || return false
    lbfgs_keys = ("reference_mle", "negative_controls")
    for k in keys(a)
        ks = string(k)
        ok = if ks in lbfgs_keys
            _json_approx_equal(a[k], b[ks]; rtol = 1.0e-4, atol = 1.0e-6)
        else
            _json_approx_equal(a[k], b[ks]; rtol = 1.0e-8, atol = 1.0e-10)
        end
        ok || return false
    end
    return true
end

"""
    verify_severity_estimation_fixtures(fixtures_dir::AbstractString) -> Bool

Regenerate all `severity-estimation` fixtures into a temporary directory and
verify CSV byte equality and structural JSON parity against `fixtures_dir`.

# Arguments
- `fixtures_dir::AbstractString`: Path to the committed `severity-estimation` fixtures directory.

# Returns
- `Bool`: `true` when every regenerated CSV and JSON file matches `fixtures_dir`.

# Examples
```julia
root = pkgdir(EpiAwareSkills)
dir = joinpath(root, "skills", "severity-estimation", "assets", "fixtures")
EpiAwareSkills.SeverityEstimationFixtures.verify_severity_estimation_fixtures(dir)
```
"""
function verify_severity_estimation_fixtures(fixtures_dir::AbstractString)::Bool
    return mktempdir() do tmp
        generate_severity_estimation_fixtures(tmp)
        for (dir, _, files) in walkdir(tmp)
            for f in sort(files)
                f == "SHA256SUMS" && continue
                p_new = joinpath(dir, f)
                rel = relpath(p_new, tmp)
                p_old = joinpath(fixtures_dir, rel)
                if !isfile(p_old)
                    @warn "Missing committed fixture file" rel
                    return false
                end
                if endswith(f, ".json")
                    a = JSON.parse(read(p_old, String))
                    b = JSON.parse(read(p_new, String))
                    rel_posix = replace(rel, '\\' => '/')
                    ok = if rel_posix == "reference/tier2/S2_competing_risks_linelist.json"
                        _s2_tier2_json_approx_equal(a, b)
                    else
                        _json_approx_equal(a, b)
                    end
                    if !ok
                        @warn "Fixture JSON parity mismatch" rel
                        return false
                    end
                else
                    if read(p_old) != read(p_new)
                        @warn "Fixture raw byte mismatch" rel
                        return false
                    end
                end
            end
        end
        return true
    end
end

end
