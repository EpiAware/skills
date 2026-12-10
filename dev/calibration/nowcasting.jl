# Maintainer-only 50-seed multi-paradigm and Bayesian NUTS calibration script
# for `nowcasting` canonical fixtures (`N1`–`N3`).
# Not executed during `Pkg.test()` / CI.
#
# Usage (from repository root):
#   julia --project=dev/calibration -e 'using Pkg; Pkg.instantiate()'
#   julia --project=dev/calibration -t auto dev/calibration/nowcasting.jl
#
# Optional CLI flags:
#   --seeds=50          Number of simulation seeds per scenario (default: 50)
#   --draws=1000        Predictive draws per seed in multi-seed sweep (default: 1000)
#   --committed-only    Run committed-seed verification (1006, 6007, 11005) only
#   --bayesian          Also run Bayesian NUTS (`Wren.jl`) checks on committed seeds

# Stack the repository root on `LOAD_PATH` so `EpiAwareSkills` loads alongside
# `Wren` without a `FlexiChains` weak-compat conflict in `dev/calibration/Project.toml`.
const _REPO_ROOT = dirname(dirname(@__DIR__))
if !(_REPO_ROOT in LOAD_PATH)
    push!(LOAD_PATH, _REPO_ROOT)
end

using ADTypes: AutoForwardDiff
using ComposableRecurrences: Convolution, Primary, Recurrence, contributions
using Distributions: Gamma
using EpiAwareSkills: EpiAwareSkills
using FlexiChains: FlexiChains
using ForwardDiff: ForwardDiff
using JSON: JSON
using Printf: @printf
using Random: AbstractRNG, MersenneTwister
using Statistics: mean, median
using Wren: @wren, iid, nuts
using Wren.Dists: NegativeBinomial as WrenNB, Normal as WrenNormal

const _NF = EpiAwareSkills.NowcastingFixtures

function _build_scenarios()
    D = 14
    gi = [0.05, 0.2, 0.3, 0.25, 0.12, 0.08]

    # N1: Stationary delay, growing epidemic, NB overdispersed (seed 1006)
    T1 = 42
    R1 = Float64[t <= 32 ? 1.5 : 1.32 for t in 1:T1]
    lam1 = 0.22 .* Recurrence(gi)(R1; history = fill(12.0, length(gi)))
    w1 = EpiAwareSkills.FixtureUtils.censored_pmf(Gamma(1.05, 4.0), D)
    delay1 = Convolution(w1)
    exp1 = contributions(delay1, lam1; indexing = Primary(), stop = T1 + D)
    P1_true = repeat(w1, 1, T1)
    F1_true = _NF._reported_share(delay1, T1)
    active1 = (T1 - 7):T1
    rules1 = Dict{String, Any}(
        "max_mean_wis" => 56.0,
        "min_covered_days" => 5,
        "n_active_days" => length(active1),
        "interval_90_width_min" => 60.0,
        "interval_90_width_max" => 420.0,
        "max_abs_rel_bias" => 0.18,
        "max_abs_mean_implied_completeness_err" => 0.07,
        "max_abs_completeness_err" => 0.085,
        "max_rel_mean_wis" => 1.0,
        "max_rel_mean_crps" => 1.0,
    )

    # N2: Report-date weekend logit-hazard, Sunday cutoff (seed 6007)
    T2 = 56
    lam2 = Float64[200.0 + 50.0 * sin(2 * pi * t / 56.0) for t in 1:T2]
    beta2 = _NF._pmf_to_logit_hazard(
        EpiAwareSkills.FixtureUtils.censored_pmf(Gamma(1.05, 3.0), D)
    )
    eta2 = Float64[mod1(s, 7) >= 6 ? -1.4 : 0.0 for s in 1:(T2 + D)]
    delay2 = _NF._hazard_delay_operator(beta2, eta2)
    exp2 = contributions(delay2, lam2; indexing = Primary(), stop = T2 + D)
    P2_true = contributions(delay2, ones(T2); indexing = Primary(), stop = T2 + D)
    F2_true = _NF._reported_share(delay2, T2)
    active2 = (T2 - 6):T2
    rules2 = Dict{String, Any}(
        "max_mean_wis" => 50.0,
        "min_covered_days" => 4,
        "n_active_days" => length(active2),
        "interval_90_width_min" => 50.0,
        "interval_90_width_max" => 360.0,
        "max_abs_rel_bias" => 0.18,
        "max_abs_mean_implied_completeness_err" => 0.07,
        "max_abs_completeness_err" => 0.1,
        "max_rel_mean_wis" => 0.75,
        "max_rel_mean_crps" => 0.75,
        "max_rel_energy_score" => 0.75,
    )

    # N3: Report-date logistic slowdown hazard / backlog (seed 11005)
    T3 = 63
    lam3 = Float64[220.0 + 40.0 * cos(2 * pi * t / 63.0) for t in 1:T3]
    beta3 = _NF._pmf_to_logit_hazard(
        EpiAwareSkills.FixtureUtils.censored_pmf(Gamma(1.05, 1.0), D)
    )
    eta3 = Float64[-2.0 / (1.0 + exp(-(s - 35.0) / 3.0)) for s in 1:(T3 + D)]
    delay3 = _NF._hazard_delay_operator(beta3, eta3)
    exp3 = contributions(delay3, lam3; indexing = Primary(), stop = T3 + D)
    P3_true = contributions(delay3, ones(T3); indexing = Primary(), stop = T3 + D)
    F3_true = _NF._reported_share(delay3, T3)
    active3 = (T3 - 7):T3
    rules3 = Dict{String, Any}(
        "max_mean_wis" => 48.0,
        "min_covered_days" => 5,
        "n_active_days" => length(active3),
        "interval_90_width_min" => 50.0,
        "interval_90_width_max" => 360.0,
        "max_abs_rel_bias" => 0.18,
        "max_abs_mean_implied_completeness_err" => 0.07,
        "max_abs_completeness_err" => 0.1,
        "max_rel_mean_wis" => 0.65,
        "max_rel_mean_crps" => 0.65,
        "max_rel_energy_score" => 0.65,
    )

    return [
        (
            id = "N1_stationary_overdispersed",
            D = D,
            T = T1,
            lam = lam1,
            expected = exp1,
            P_true = P1_true,
            F_true = F1_true,
            phi = 2.0,
            active = active1,
            committed_seed = 1006,
            seed_start = 1001,
            gam_mode = :stationary,
            rules = rules1,
        ),
        (
            id = "N2_report_day_of_week",
            D = D,
            T = T2,
            lam = lam2,
            expected = exp2,
            P_true = P2_true,
            F_true = F2_true,
            phi = 4.0,
            active = active2,
            committed_seed = 6007,
            seed_start = 6001,
            gam_mode = :dow,
            rules = rules2,
        ),
        (
            id = "N3_time_varying_delay",
            D = D,
            T = T3,
            lam = lam3,
            expected = exp3,
            P_true = P3_true,
            F_true = F3_true,
            phi = 4.0,
            active = active3,
            committed_seed = 11005,
            seed_start = 11001,
            gam_mode = :window28,
            rules = rules3,
        ),
    ]
end

function _simulate_dataset(spec, seed::Int)
    cells = _NF._simulate_triangle_nb(spec.expected, spec.phi, MersenneTwister(seed))
    obs = _NF._truncate_triangle(cells, spec.T)
    eventual = vec(sum(@view(cells[:, 1:spec.T]); dims = 1))
    to_date = _NF._observed_to_date(obs)
    return (; cells, obs, eventual, to_date)
end

function _scenario_estimators(spec)
    if spec.id == "N1_stationary_overdispersed"
        return [
            (
                name = "oracle",
                role = :ref,
                fit = (sim, nd, rng) -> (
                    draws = _NF._oracle_draws(
                        spec.lam, spec.P_true, spec.phi, sim.to_date, spec.D, nd, rng
                    ),
                    F = spec.F_true,
                ),
            ),
            (
                name = "cl_w14_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = 14, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "cl_w21_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = 21, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "cl_w28_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = 28, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "cl_all_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = nothing, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "cl_w14_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = 14, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "cl_w21_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = 21, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "cl_w28_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = 28, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "cl_all_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = nothing, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "joint_parametric_nb",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_joint_nb_stationary(
                    sim.obs; n_draws = nd, rng = rng
                ),
            ),
            (
                name = "nonparametric_gam_nb",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_gam_nb(
                    sim.obs; mode = :stationary, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "bug_unadjusted_to_date",
                role = :bug,
                fit = (sim, nd, _) -> (
                    draws = repeat(Float64.(sim.to_date)', nd, 1), F = nothing,
                ),
            ),
            (
                name = "bug_unconditioned_raw_colsum",
                role = :bug,
                fit = (sim, nd, rng) -> _NF._fit_unconditioned_raw_delay(
                    sim.obs; n_draws = nd, rng = rng
                ),
            ),
            (
                name = "bug_poisson_only",
                role = :bug,
                fit = (sim, nd, rng) -> _NF._fit_poisson_only(
                    sim.obs; n_draws = nd, rng = rng
                ),
            ),
        ]
    elseif spec.id == "N2_report_day_of_week"
        return [
            (
                name = "oracle",
                role = :ref,
                fit = (sim, nd, rng) -> (
                    draws = _NF._oracle_draws(
                        spec.lam, spec.P_true, spec.phi, sim.to_date, spec.D, nd, rng
                    ),
                    F = spec.F_true,
                ),
            ),
            (
                name = "dow_cl_w28_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = 28, stratify_dow = true, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "dow_cl_all_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = nothing, stratify_dow = true, M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "dow_cl_w28_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = 28, stratify_dow = true, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "dow_cl_all_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = nothing, stratify_dow = true, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "joint_dow_nb",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_joint_nb_dow(
                    sim.obs; n_draws = nd, rng = rng
                ),
            ),
            (
                name = "nonparametric_gam_dow_nb",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_gam_nb(
                    sim.obs; mode = :dow, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "bug_unadjusted_to_date",
                role = :bug,
                fit = (sim, nd, _) -> (
                    draws = repeat(Float64.(sim.to_date)', nd, 1), F = nothing,
                ),
            ),
            (
                name = "bug_stationary_cl",
                role = :bug,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; stratify_dow = false, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "bug_stationary_joint_nb",
                role = :bug,
                fit = (sim, nd, rng) -> _NF._fit_joint_nb_stationary(
                    sim.obs; n_draws = nd, rng = rng
                ),
            ),
        ]
    else
        return [
            (
                name = "oracle",
                role = :ref,
                fit = (sim, nd, rng) -> (
                    draws = _NF._oracle_draws(
                        spec.lam, spec.P_true, spec.phi, sim.to_date, spec.D, nd, rng
                    ),
                    F = spec.F_true,
                ),
            ),
            (
                name = "win_cl_w14_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = 14, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "win_cl_w21_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = 21, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "win_cl_w28_per_h",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = 28, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "win_cl_w14_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = 14, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "win_cl_w21_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = 21, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "win_cl_w28_pooled_raw",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs;
                    window = 28, pooled_phi = true, raw_ratio = true,
                    M = 14, n_draws = nd, rng = rng,
                ),
            ),
            (
                name = "joint_time_varying_nb",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_joint_nb_timevarying(
                    sim.obs; n_draws = nd, rng = rng
                ),
            ),
            (
                name = "nonparametric_gam_w28_nb",
                role = :ref,
                fit = (sim, nd, rng) -> _NF._fit_gam_nb(
                    sim.obs; mode = :window28, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "bug_unadjusted_to_date",
                role = :bug,
                fit = (sim, nd, _) -> (
                    draws = repeat(Float64.(sim.to_date)', nd, 1), F = nothing,
                ),
            ),
            (
                name = "bug_global_stationary_cl",
                role = :bug,
                fit = (sim, nd, rng) -> _NF._fit_chain_ladder_nb(
                    sim.obs; window = nothing, M = 14, n_draws = nd, rng = rng
                ),
            ),
            (
                name = "bug_global_stationary_nb",
                role = :bug,
                fit = (sim, nd, rng) -> _NF._fit_joint_nb_stationary(
                    sim.obs; n_draws = nd, rng = rng
                ),
            ),
        ]
    end
end

function _smooth_time_basis(T::Int; n_knots::Int = 6)::Matrix{Float64}
    # Intercept, linear trend, and `n_knots` Gaussian RBFs spanning [0, 1].
    u = range(0.0, 1.0; length = T)
    centers = range(0.0, 1.0; length = n_knots)
    bw = 1.2 / max(n_knots - 1, 1)
    B = Matrix{Float64}(undef, T, n_knots + 2)
    for t in 1:T
        B[t, 1] = 1.0
        B[t, 2] = u[t] - 0.5
        for k in 1:n_knots
            B[t, k + 2] = exp(-0.5 * ((u[t] - centers[k]) / bw)^2)
        end
    end
    return B
end

function _delay_hazard_basis(D::Int)::Matrix{Float64}
    # Smooth discrete-hazard basis over delays d = 0..D-1 (beta_D fixed high).
    B = Matrix{Float64}(undef, D, 4)
    for d in 0:(D - 1)
        x = d / D
        B[d + 1, 1] = 1.0
        B[d + 1, 2] = log(d + 1.0)
        B[d + 1, 3] = x
        B[d + 1, 4] = x^2
    end
    return B
end

function _build_wren_hazard_pmf(
        c_delay, eta6, B_delay::Matrix{Float64}, T::Int, D::Int, t_start::Int, use_dow::Bool
    )
    T_el = use_dow ? promote_type(eltype(c_delay), eltype(eta6)) : eltype(c_delay)
    beta_base = B_delay * c_delay
    P = Matrix{T_el}(undef, D + 1, T)
    for t in 1:T
        surv = one(T_el)
        total = zero(T_el)
        for d in 0:(D - 1)
            lin = beta_base[d + 1]
            if use_dow
                dow = mod1((t_start + t - 1) + d, 7)
                if dow > 1
                    lin += eta6[dow - 1]
                end
            end
            h = inv(one(T_el) + exp(-clamp(lin, T_el(-12.0), T_el(12.0))))
            m = surv * h
            P[d + 1, t] = m
            total += m
            surv *= (one(T_el) - h)
        end
        # Final delay class d = D captures remaining mass before normalisation.
        m_last = surv
        P[D + 1, t] = m_last
        total += m_last
        inv_tot = inv(max(total, T_el(1.0e-12)))
        for j in 1:(D + 1)
            P[j, t] = max(P[j, t] * inv_tot, T_el(1.0e-12))
        end
    end
    return P
end

@wren function _wren_nowcast_nb(
        y_obs, t_obs, d_obs, B_time, B_delay, T, D, t_start, use_dow, log_y_init
    )
    a0 ~ WrenNormal(log_y_init, 1.5)
    a_slope ~ WrenNormal(0.0, 2.0)
    a_rbf ~ iid(WrenNormal(0.0, 0.5), size(B_time, 2) - 2)
    c_delay ~ iid(WrenNormal(0.0, 1.5), size(B_delay, 2))
    eta6 ~ iid(WrenNormal(0.0, 1.5), 6)
    log_phi ~ WrenNormal(log(5.0), 1.0)

    log_lam = a0 .+ a_slope .* @view(B_time[:, 2]) .+ @view(B_time[:, 3:end]) * a_rbf
    P = _build_wren_hazard_pmf(c_delay, eta6, B_delay, T, D, t_start, use_dow)
    phi = exp(clamp(log_phi, -5.0, 6.0))
    mu_obs = [
        max(exp(clamp(log_lam[t_obs[i]], -5.0, 12.0)) * P[d_obs[i] + 1, t_obs[i]], 1.0e-12)
            for i in eachindex(y_obs)
    ]
    p_obs = phi ./ (phi .+ mu_obs)

    @batch for i in eachindex(y_obs)
        @observe y_obs[i] ~ WrenNB(phi, p_obs[i])
    end
    return (log_lam, phi)
end

"""
    fit_bayesian_wren_nb(obs; mode = :stationary, n_iters = 500, n_chains = 2, rng = MersenneTwister(990))

Fit a Bayesian smooth-incidence, discrete-hazard Negative Binomial reporting-triangle
model using `Wren.jl` NUTS (`AutoForwardDiff`) and return posterior predictive
completed-count draws and posterior mean completeness `F`.
"""
function fit_bayesian_wren_nb(
        obs::AbstractMatrix{Int};
        mode::Symbol = :stationary,
        n_iters::Int = 500,
        n_chains::Int = 2,
        rng::AbstractRNG = MersenneTwister(990),
    )
    D = size(obs, 1) - 1
    T_full = size(obs, 2)
    t_start = mode == :window28 ? max(1, T_full - 27) : 1
    sub = obs[:, t_start:T_full]
    T = size(sub, 2)
    use_dow = mode == :dow
    to_date_full = _NF._observed_to_date(obs)
    to_date = to_date_full[t_start:T_full]
    log_y_init = log(max(mean(Float64.(to_date[1:min(7, T)])), 10.0))

    B_time = _smooth_time_basis(T; n_knots = 6)
    B_delay = _delay_hazard_basis(D)

    y_obs = Int[]
    t_obs = Int[]
    d_obs = Int[]
    for t in 1:T
        max_d = min(D, T - t)
        for d in 0:max_d
            push!(y_obs, sub[d + 1, t])
            push!(t_obs, t)
            push!(d_obs, d)
        end
    end

    model = _wren_nowcast_nb(
        y_obs, t_obs, d_obs, B_time, B_delay, T, D, t_start, use_dow, log_y_init
    )
    chain = nuts(
        rng, model, n_iters, n_chains; adtype = AutoForwardDiff(), progress = false
    )

    a0_s = vec(Array(chain[:a0]))
    a_slope_s = vec(Array(chain[:a_slope]))
    a_rbf_s = vec(Array(chain[:a_rbf]))
    c_delay_s = vec(Array(chain[:c_delay]))
    eta6_s = vec(Array(chain[:eta6]))
    log_phi_s = vec(Array(chain[:log_phi]))
    divergences = sum(vec(Array(chain[FlexiChains.Extra(:is_divergent)])))

    n_draws = length(a0_s)
    draws = zeros(Float64, n_draws, T_full)
    for t_f in 1:T_full
        draws[:, t_f] .= Float64(to_date_full[t_f])
    end
    F_acc = zeros(Float64, T)

    for s in 1:n_draws
        log_lam = a0_s[s] .+ a_slope_s[s] .* @view(B_time[:, 2]) .+
            @view(B_time[:, 3:end]) * a_rbf_s[s]
        P = _build_wren_hazard_pmf(
            c_delay_s[s], eta6_s[s], B_delay, T, D, t_start, use_dow
        )
        phi = exp(log_phi_s[s])
        for t in 1:T
            h = T - t
            F_acc[t] += sum(@view(P[1:min(D + 1, h + 1), t]))
            if h < D
                lam_t = exp(log_lam[t])
                rem = 0
                for d in (h + 1):D
                    rem += rand(rng, _NF._nb_dist(lam_t * P[d + 1, t], phi))
                end
                draws[s, t_start + t - 1] = to_date[t] + rem
            end
        end
    end

    F_full = ones(Float64, T_full)
    for t in 1:T
        F_full[t_start + t - 1] = F_acc[t] / n_draws
    end
    return (draws = draws, F = F_full, divergences = divergences)
end

function verify_committed_seeds(; n_draws::Int = 2000)
    fixtures_dir = joinpath(_REPO_ROOT, "skills", "nowcasting", "assets", "fixtures")
    println("=== Committed-seed verification (1006, 6007, 11005; n_draws=$(n_draws)) ===")
    all_ok = true
    mktempdir() do tmp
        res = _NF._generate_details(tmp; write_sums = false, n_draws = n_draws)
        pairs = (
            ("N1_stationary_overdispersed", res.n1),
            ("N2_report_day_of_week", res.n2),
            ("N3_time_varying_delay", res.n3),
        )
        for (id, blk) in pairs
            committed = JSON.parse(
                read(joinpath(fixtures_dir, "reference", "tier2", "$(id).json"), String)
            )
            base_c = committed["stationary_conjugate_baseline"]
            base_r = blk.baseline
            wis_diff = abs(Float64(base_r["mean_wis"]) - Float64(base_c["mean_wis"]))
            println("\nScenario: $(id) (seed=$(committed["seed"]))")
            @printf(
                "  %-44s  WIS=%6.2f (committed=%6.2f, diff=%.3f)  ES=%6.2f  VS=%6.1f\n",
                "stationary_conjugate_baseline",
                Float64(base_r["mean_wis"]),
                Float64(base_c["mean_wis"]),
                wis_diff,
                Float64(base_r["energy_score"]),
                Float64(base_r["variogram_score"]),
            )
            for (k, v) in sort(collect(blk.refs); by = first)
                pF = _NF.passes_tier2(
                    v, blk.rules; check_explicit_F = true, baseline = base_r
                )
                pNoF = _NF.passes_tier2(
                    v, blk.rules; check_explicit_F = false, baseline = base_r
                )
                all_ok &= pF && pNoF
                @printf(
                    "  [REF] %-38s  pF=%-5s pNoF=%-5s  WIS=%6.2f  rWIS=%.3f  rCRPS=%.3f  rES=%.3f  cov=%d/%d\n",
                    k,
                    string(pF),
                    string(pNoF),
                    Float64(v["mean_wis"]),
                    Float64(v["mean_wis"]) / Float64(base_r["mean_wis"]),
                    Float64(v["mean_crps"]) / Float64(base_r["mean_crps"]),
                    Float64(v["energy_score"]) / Float64(base_r["energy_score"]),
                    Int(v["covered_90_days"]),
                    Int(v["n_active_days"]),
                )
            end
            for (k, v) in sort(collect(blk.bugs); by = first)
                pF = _NF.passes_tier2(
                    v, blk.rules; check_explicit_F = true, baseline = base_r
                )
                pNoF = _NF.passes_tier2(
                    v, blk.rules; check_explicit_F = false, baseline = base_r
                )
                all_ok &= (!pF) && (!pNoF)
                @printf(
                    "  [BUG] %-38s  pF=%-5s pNoF=%-5s  WIS=%6.2f  rWIS=%.3f  rCRPS=%.3f  rES=%.3f  cov=%d/%d\n",
                    k,
                    string(pF),
                    string(pNoF),
                    Float64(v["mean_wis"]),
                    Float64(v["mean_wis"]) / Float64(base_r["mean_wis"]),
                    Float64(v["mean_crps"]) / Float64(base_r["mean_crps"]),
                    Float64(v["energy_score"]) / Float64(base_r["energy_score"]),
                    Int(v["covered_90_days"]),
                    Int(v["n_active_days"]),
                )
            end
        end
    end
    println("\nCommitted-seed verification passed: $(all_ok)")
    return all_ok
end

function run_calibration(; n_seeds::Int = 50, n_draws::Int = 1000)
    scenarios = _build_scenarios()
    println(
        "\n=== Multi-paradigm $(n_seeds)-seed calibration across N1, N2, N3 " *
            "(n_draws=$(n_draws), threads=$(Threads.nthreads())) ===",
    )
    results = Dict{String, Any}()

    for spec in scenarios
        seeds = collect(spec.seed_start:(spec.seed_start + n_seeds - 1))
        estimators = _scenario_estimators(spec)
        n_est = length(estimators)

        pass_F = zeros(Int, n_est, n_seeds)
        pass_noF = zeros(Int, n_est, n_seeds)
        pass_rel = zeros(Int, n_est, n_seeds)
        wis_mat = zeros(Float64, n_est, n_seeds)
        rwis_mat = zeros(Float64, n_est, n_seeds)
        cov_mat = zeros(Float64, n_est, n_seeds)
        bias_mat = zeros(Float64, n_est, n_seeds)
        imp_mat = zeros(Float64, n_est, n_seeds)
        df_mat = fill(NaN, n_est, n_seeds)

        base_pass = zeros(Int, n_seeds)
        base_wis = zeros(Float64, n_seeds)

        Threads.@threads for si in 1:n_seeds
            seed = seeds[si]
            sim = _simulate_dataset(spec, seed)
            cb = _NF._fit_stationary_conjugate_baseline(
                sim.obs; n_draws = n_draws, rng = MersenneTwister(10_000 * seed + 1)
            )
            sb = _NF._stationary_conjugate_summary(
                cb, sim.eventual, sim.to_date, spec.active, spec.F_true
            )
            base_wis[si] = Float64(sb["mean_wis"])
            base_pass[si] = _NF.passes_tier2(
                    sb, spec.rules; check_explicit_F = true, baseline = sb
                ) ? 1 : 0

            for (ei, est) in enumerate(estimators)
                fit_res = est.fit(
                    sim, n_draws, MersenneTwister(10_000 * seed + 100 * ei)
                )
                s = _NF._score_summary(
                    fit_res.draws, sim.eventual, sim.to_date, spec.active,
                    fit_res.F, spec.F_true,
                )
                pass_F[ei, si] = _NF.passes_tier2(
                        s, spec.rules; check_explicit_F = true
                    ) ? 1 : 0
                pass_noF[ei, si] = _NF.passes_tier2(
                        s, spec.rules; check_explicit_F = false
                    ) ? 1 : 0
                pass_rel[ei, si] = _NF.passes_tier2(
                        s, spec.rules; check_explicit_F = true, baseline = sb
                    ) ? 1 : 0
                wis_mat[ei, si] = Float64(s["mean_wis"])
                rwis_mat[ei, si] = Float64(s["mean_wis"]) / Float64(sb["mean_wis"])
                cov_mat[ei, si] = Float64(s["covered_90_days"])
                bias_mat[ei, si] = abs(Float64(s["rel_bias"]))
                imp_mat[ei, si] = abs(Float64(s["mean_implied_completeness_err"]))
                if haskey(s, "max_abs_completeness_err")
                    df_mat[ei, si] = Float64(s["max_abs_completeness_err"])
                end
            end
        end

        println("\nScenario: $(spec.id) (seeds $(first(seeds))..$(last(seeds)))")
        @printf(
            "  %-28s  passF=%2d/%2d  medWIS=%6.2f\n",
            "stationary_conjugate_base",
            sum(base_pass),
            n_seeds,
            median(base_wis),
        )
        println(
            "  Role  Estimator                     passF   passNoF  passRel  medWIS   medrWIS  medCov  med|Bias|  med|ImpF|  med|dF|",
        )
        rows = NamedTuple[]
        for (ei, est) in enumerate(estimators)
            tag = est.role == :ref ? "REF " : "BUG "
            pF = sum(@view(pass_F[ei, :]))
            pNoF = sum(@view(pass_noF[ei, :]))
            pRel = sum(@view(pass_rel[ei, :]))
            m_wis = median(@view(wis_mat[ei, :]))
            m_rwis = median(@view(rwis_mat[ei, :]))
            m_cov = median(@view(cov_mat[ei, :]))
            m_bias = median(@view(bias_mat[ei, :]))
            m_imp = median(@view(imp_mat[ei, :]))
            df_vals = filter(!isnan, collect(@view(df_mat[ei, :])))
            m_df = isempty(df_vals) ? NaN : median(df_vals)
            @printf(
                "  %s  %-28s  %2d/%2d   %2d/%2d    %2d/%2d   %6.2f   %6.3f   %5.1f    %6.3f     %6.3f     %6.3f\n",
                tag,
                est.name,
                pF, n_seeds,
                pNoF, n_seeds,
                pRel, n_seeds,
                m_wis,
                m_rwis,
                m_cov,
                m_bias,
                m_imp,
                m_df,
            )
            push!(
                rows,
                (;
                    name = est.name,
                    role = est.role,
                    pass_F = pF,
                    pass_noF = pNoF,
                    pass_rel = pRel,
                    med_wis = m_wis,
                    med_rwis = m_rwis,
                ),
            )
        end
        results[spec.id] = rows
    end
    return results
end

function run_bayesian_calibration(; n_iters::Int = 400, n_chains::Int = 2)
    scenarios = _build_scenarios()
    println(
        "\n=== Bayesian NUTS (`Wren.jl`) committed-seed calibration " *
            "($(n_chains) chains x $(n_iters) draws) ===",
    )
    all_ok = true
    for spec in scenarios
        sim = _simulate_dataset(spec, spec.committed_seed)
        cb = _NF._fit_stationary_conjugate_baseline(
            sim.obs; n_draws = 2000, rng = MersenneTwister(9050 + spec.committed_seed)
        )
        sb = _NF._stationary_conjugate_summary(
            cb, sim.eventual, sim.to_date, spec.active, spec.F_true
        )
        fit = fit_bayesian_wren_nb(
            sim.obs;
            mode = spec.gam_mode,
            n_iters = n_iters,
            n_chains = n_chains,
            rng = MersenneTwister(spec.committed_seed + 500),
        )
        s = _NF._score_summary(
            fit.draws, sim.eventual, sim.to_date, spec.active, fit.F, spec.F_true
        )
        pF = _NF.passes_tier2(s, spec.rules; check_explicit_F = true, baseline = sb)
        pNoF = _NF.passes_tier2(s, spec.rules; check_explicit_F = false, baseline = sb)
        all_ok &= pF && pNoF
        @printf(
            "  %-28s  seed=%5d  pF=%-5s pNoF=%-5s  WIS=%6.2f  rWIS=%.3f  rCRPS=%.3f  rES=%.3f  cov=%d/%d  div=%d\n",
            spec.id,
            spec.committed_seed,
            string(pF),
            string(pNoF),
            Float64(s["mean_wis"]),
            Float64(s["mean_wis"]) / Float64(sb["mean_wis"]),
            Float64(s["mean_crps"]) / Float64(sb["mean_crps"]),
            Float64(s["energy_score"]) / Float64(sb["energy_score"]),
            Int(s["covered_90_days"]),
            Int(s["n_active_days"]),
            fit.divergences,
        )
    end
    println("Bayesian NUTS calibration passed: $(all_ok)")
    return all_ok
end

function _parse_cli_args(args::Vector{String})
    n_seeds = 50
    n_draws = 1000
    committed_only = false
    run_bayesian = false
    for arg in args
        if startswith(arg, "--seeds=")
            n_seeds = parse(Int, split(arg, "="; limit = 2)[2])
        elseif startswith(arg, "--draws=")
            n_draws = parse(Int, split(arg, "="; limit = 2)[2])
        elseif arg == "--committed-only"
            committed_only = true
        elseif arg == "--bayesian"
            run_bayesian = true
        end
    end
    return (; n_seeds, n_draws, committed_only, run_bayesian)
end

if abspath(PROGRAM_FILE) == @__FILE__
    opts = _parse_cli_args(ARGS)
    ok_committed = verify_committed_seeds(; n_draws = 2000)
    ok_committed || error("Committed-seed verification failed.")
    if !opts.committed_only
        run_calibration(; n_seeds = opts.n_seeds, n_draws = opts.n_draws)
    end
    if opts.run_bayesian
        ok_bayes = run_bayesian_calibration()
        ok_bayes || error("Bayesian NUTS calibration failed.")
    end
end
