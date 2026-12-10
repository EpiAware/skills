# Maintainer-only 50-seed calibration script for `rt-estimation` Tier 2 bands.
# Not executed during `Pkg.test()` / CI.
#
# Usage (from repository root):
#   julia --project=dev/calibration -e 'using Pkg; Pkg.instantiate()'
#   julia --project=dev/calibration dev/calibration/rt_estimation.jl

# Stack the repository root on `LOAD_PATH` so `EpiAwareSkills` and its
# dependencies load cleanly alongside `dev/calibration/Project.toml`.
const _REPO_ROOT = dirname(dirname(@__DIR__))
if !(_REPO_ROOT in LOAD_PATH)
    push!(LOAD_PATH, _REPO_ROOT)
end

using ComposableRecurrences: ComposableRecurrences, Convolution, Recurrence
using Distributions: Gamma, NegativeBinomial, Poisson, logpdf
using EpiAwareSkills: EpiAwareSkills
using ForwardDiff: ForwardDiff
using LinearAlgebra: I, Symmetric, cholesky, diag, dot, eigen
using Optim: LBFGS, Optim, optimize
using Statistics: cor, mean, median

const _MOD = EpiAwareSkills.RtEstimationFixtures
const _CR = ComposableRecurrences
const _VALID_MODEL_TYPES = (:rw1, :rw2, :ar1, :gp)
const _VALID_OBS_TYPES = (:nb, :poisson)

function _forward_ad(
        R::AbstractVector{T},
        log_I0::T,
        gi::AbstractVector{<:Real},
        w::AbstractVector{<:Real};
        completeness::Union{Nothing, AbstractVector{<:Real}} = nothing,
        dow_mult::Union{Nothing, AbstractVector{T}} = nothing,
    ) where {T <: Real}
    h_len = max(length(gi), length(w) - 1)
    ren = Recurrence(gi)
    r0 = _CR.growth(ren, R[1]).rate
    seed = _CR.exponential_history(exp(log_I0), r0, h_len)
    inf = ren(R; history = seed)
    mu = Convolution(w)(inf; history = seed)
    if completeness !== nothing
        mu = mu .* completeness
    end
    if dow_mult !== nothing
        Tlen = length(mu)
        mu = [mu[t] * dow_mult[mod1(t, 7)] for t in 1:Tlen]
    end
    return (; I_t = inf, mu_t = mu)
end

function _matern32_prec(T::Int, alpha::Float64, ell::Float64)
    K = Matrix{Float64}(undef, T, T)
    s3 = sqrt(3.0)
    for i in 1:T, j in 1:T
        d = abs(i - j) / ell
        K[i, j] = (alpha^2) * (1.0 + s3 * d) * exp(-s3 * d)
    end
    for i in 1:T
        K[i, i] += 1.0e-5
    end
    F = cholesky(Symmetric(K))
    P = inv(F)
    ldet = 2.0 * sum(log.(diag(F.U)))
    return Symmetric(0.5 * (P + P')), ldet
end

function fit_generative_eb(
        y::AbstractVector{<:Integer},
        gi::AbstractVector{<:Real},
        w::AbstractVector{<:Real};
        completeness = nothing,
        model_type::Symbol = :rw1,
        obs_type::Symbol = :nb,
        fit_dow::Bool = false,
    )
    model_type in _VALID_MODEL_TYPES || throw(
        ArgumentError(
            "Unsupported model_type=$(repr(model_type)); expected one of $_VALID_MODEL_TYPES",
        ),
    )
    obs_type in _VALID_OBS_TYPES || throw(
        ArgumentError(
            "Unsupported obs_type=$(repr(obs_type)); expected one of $_VALID_OBS_TYPES",
        ),
    )
    T = length(y)
    log_y_init = log(max(mean(y[1:min(7, T)]), 1.0))
    hypers = if model_type == :rw1
        [(0.04, 0.0), (0.08, 0.0), (0.14, 0.0), (0.22, 0.0)]
    elseif model_type == :ar1
        [(0.05, 0.94), (0.1, 0.94), (0.16, 0.94), (0.12, 0.85)]
    elseif model_type == :rw2
        [(0.01, 0.0), (0.025, 0.0), (0.06, 0.0), (0.12, 0.0)]
    else
        [(0.35, 10.0), (0.45, 14.0), (0.45, 22.0), (0.35, 30.0)]
    end

    idx = T + 1
    idx_phi = obs_type == :nb ? (idx += 1) : 0
    idx_muR = model_type in (:ar1, :gp) ? (idx += 1) : 0
    idx_dow = fit_dow ? ((idx + 1):(idx + 6)) : (1:0)
    npar = fit_dow ? idx + 6 : idx

    best = nothing
    best_score = -Inf
    prev_th = nothing

    for (h1, h2) in hypers
        P_gp = nothing
        ldet_gp = 0.0
        if model_type == :gp
            P_gp, ldet_gp = _matern32_prec(T, h1, h2)
        end

        function neg_log_post(theta::AbstractVector{S}) where {S <: Real}
            log_R = theta[1:T]
            R = exp.(log_R)
            log_I0 = theta[T + 1]
            (all(isfinite, R) && isfinite(log_I0)) || return S(Inf)
            dow_mult = nothing
            lp = zero(S)
            if fit_dow
                z = vcat(theta[idx_dow], zero(S))
                ez = exp.(z .- maximum(z))
                dow_mult = S(7.0) .* (ez ./ sum(ez))
                lp += -S(0.5) * sum(theta[idx_dow] .^ 2)
            end
            fwd = _forward_ad(
                R,
                log_I0,
                gi,
                w;
                completeness = completeness,
                dow_mult = dow_mult,
            )
            if obs_type == :nb
                phi = max(exp(theta[idx_phi]), S(1.0e-6))
                isfinite(phi) || return S(Inf)
                for t in 1:T
                    mu = max(fwd.mu_t[t], S(1.0e-12))
                    p = phi / (phi + mu)
                    (isfinite(p) && zero(p) < p <= one(p)) || return S(Inf)
                    lp += logpdf(NegativeBinomial(phi, p), y[t])
                end
                lp += -S(0.5) * ((theta[idx_phi] - log(15.0)) / 1.5)^2
            else
                for t in 1:T
                    mu = max(fwd.mu_t[t], S(1.0e-12))
                    isfinite(mu) || return S(Inf)
                    lp += logpdf(Poisson(mu), y[t])
                end
            end
            lp += -S(0.5) * ((log_I0 - log_y_init) / 1.5)^2
            if model_type == :rw1
                sig = h1
                lp += -S(0.5) * (log_R[1] / 0.5)^2
                for t in 2:T
                    lp += -log(sig) - S(0.5) * ((log_R[t] - log_R[t - 1]) / sig)^2 -
                        S(0.5) * log(2 * pi)
                end
            elseif model_type == :rw2
                sig = h1
                lp += -S(0.5) * (log_R[1] / 0.5)^2
                lp += -S(0.5) * ((log_R[2] - log_R[1]) / 0.25)^2
                for t in 3:T
                    d2 = log_R[t] - 2 * log_R[t - 1] + log_R[t - 2]
                    lp += -log(sig) - S(0.5) * (d2 / sig)^2 - S(0.5) * log(2 * pi)
                end
            elseif model_type == :ar1
                sig, rho = h1, h2
                muR = theta[idx_muR]
                lp += -S(0.5) * (muR / 0.5)^2
                lp += -S(0.5) * ((log_R[1] - muR) / 0.5)^2
                for t in 2:T
                    pred = muR + rho * (log_R[t - 1] - muR)
                    lp += -log(sig) - S(0.5) * ((log_R[t] - pred) / sig)^2 -
                        S(0.5) * log(2 * pi)
                end
            elseif model_type == :gp
                muR = theta[idx_muR]
                lp += -S(0.5) * (muR / 0.5)^2
                d = log_R .- muR
                lp += -S(0.5) * dot(d, P_gp * d) - S(0.5) * ldet_gp -
                    S(0.5) * T * log(2 * pi)
            end
            return -lp
        end

        theta0 = if prev_th === nothing
            v = zeros(npar)
            v[T + 1] = log_y_init
            if idx_phi > 0
                v[idx_phi] = log(15.0)
            end
            v
        else
            copy(prev_th)
        end

        g!(G, x) = ForwardDiff.gradient!(G, neg_log_post, x)
        res = optimize(
            neg_log_post,
            g!,
            theta0,
            LBFGS(),
            Optim.Options(iterations = 500, g_tol = 1.0e-5),
        )
        th = Optim.minimizer(res)
        prev_th = th
        H = ForwardDiff.hessian(neg_log_post, th)
        H_sym = Symmetric(0.5 * (H + H'))
        eig = eigen(H_sym)
        min_ev = minimum(eig.values)
        H_pd = min_ev > 1.0e-8 ? H_sym : Symmetric(H_sym + (1.0e-6 - min_ev) * I)
        ldet = sum(log.(max.(eigen(H_pd).values, 1.0e-12)))
        log_marg = -Optim.minimum(res) + 0.5 * npar * log(2 * pi) - 0.5 * ldet

        if log_marg > best_score
            best_score = log_marg
            cov_mat = inv(H_pd)
            sd_logR = sqrt.(max.(diag(cov_mat)[1:T], 1.0e-12))
            R_hat = exp.(th[1:T])
            R_lo = exp.(th[1:T] .- 1.96 .* sd_logR)
            R_hi = exp.(th[1:T] .+ 1.96 .* sd_logR)
            phi_hat = idx_phi > 0 ? exp(th[idx_phi]) : Inf
            dow_hat = if fit_dow
                z = vcat(th[idx_dow], 0.0)
                ez = exp.(z .- maximum(z))
                7.0 .* (ez ./ sum(ez))
            else
                nothing
            end
            fwd_hat = _forward_ad(
                R_hat,
                th[T + 1],
                gi,
                w;
                completeness = completeness,
                dow_mult = dow_hat,
            )
            mu_h = fwd_hat.mu_t
            var_h = obs_type == :nb ? (mu_h .+ (mu_h .^ 2) ./ phi_hat) : mu_h
            resid = (y .- mu_h) ./ sqrt.(max.(var_h, 1.0e-6))
            acf7 = cor(resid[1:(T - 7)], resid[8:T])
            best = (; R_hat, R_lo, R_hi, sd_logR, phi_hat, dow_hat, acf7)
        end
    end
    return best
end

function fit_rl_cori_centred(
        y::AbstractVector{<:Integer},
        gi::AbstractVector{<:Real},
        w::AbstractVector{<:Real};
        tau::Int = 7,
        n_iter::Int = 20,
    )
    T = length(y)
    Lw = length(w)
    pad = Lw - 1
    N_inf = T + pad
    q = zeros(N_inf)
    for s in 1:N_inf
        acc = 0.0
        for t in 1:T
            d = t + pad - s
            if 0 <= d < Lw
                acc += w[d + 1]
            end
        end
        q[s] = max(acc, 1.0e-3)
    end
    I_est = fill(max(mean(y[1:min(7, T)]), 1.0), N_inf)
    y_f = Float64.(y)
    for _ in 1:n_iter
        mu = [
            max(sum(w[d + 1] * I_est[t + pad - d] for d in 0:(Lw - 1)), 1.0e-8) for
                t in 1:T
        ]
        ratio = y_f ./ mu
        I_new = similar(I_est)
        for s in 1:N_inf
            acc = 0.0
            for t in 1:T
                d = t + pad - s
                if 0 <= d < Lw
                    acc += w[d + 1] * ratio[t]
                end
            end
            I_new[s] = I_est[s] * (acc / q[s])
        end
        I_est = max.(I_new, 1.0e-4)
    end
    Lgi = length(gi)
    I_day = I_est[(pad + 1):end]
    lam = [
        max(
            sum(gi[l] * (t + pad - l >= 1 ? I_est[t + pad - l] : I_est[1]) for l in 1:Lgi),
            1.0e-6,
        ) for t in 1:T
    ]
    half = div(tau - 1, 2)
    R_hat = Float64[
        median(
            Gamma(
                1.0 + sum(I_day[max(1, t - half):min(T, t + half)]),
                1.0 / (0.2 + sum(lam[max(1, t - half):min(T, t + half)])),
            ),
        ) for t in 1:T
    ]
    return (; R_hat)
end

function crossing_time(R::AbstractVector{<:Real}; search_range = 15:65)
    for t in search_range
        if R[t] >= 1.0 && R[t + 1] < 1.0
            return t + (R[t] - 1.0) / (R[t] - R[t + 1])
        end
    end
    return NaN
end

function run_calibration(; seeds = 101:150)
    scenarios = _MOD._build_scenarios()
    println("Calibrating rt-estimation Tier 2 bands across $(length(seeds)) seeds...")
    for s in scenarios
        sim26 = _MOD._simulate_scenario(s, _MOD._COMMITTED_SEED)
        fit_dow = s.dow_true !== nothing
        f_rw1 = fit_generative_eb(
            sim26.y,
            sim26.gi,
            sim26.w;
            completeness = sim26.comp,
            model_type = :rw1,
            fit_dow = fit_dow,
        )
        println(
            "  ",
            s.id,
            " seed=2026 rw1 phi=",
            round(f_rw1.phi_hat; digits = 2),
            " acf7=",
            round(f_rw1.acf7; digits = 3),
        )
    end
    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__
    run_calibration()
end
