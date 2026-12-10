# Canonical Static Fixtures for `rt-estimation`

These static UTF-8 CSV and JSON files verify core $R_t$ estimation behaviour without requiring a Julia runtime.
All fixtures are generated deterministically by `src/fixtures/rt_estimation.jl` using `ComposableRecurrences.jl` and `CensoredDistributions.jl` (seed `2026`).

## Conventions

- **$R_t$ indexing**: $R_t$ is indexed by **infection day** $t \in \{1, \dots, T\}$.
- **CSV `day` indexing**: CSV `day` is the **report day** (`R1`, `R3`, `R4`) or **symptom-onset day** (`R2`).
- **Shared time axis**: infection day $t$ and observation day $t$ share one integer axis `1..T`.
- **Generation interval (`gi_pmf_lag1`)**: lag-1-first PMF on lags `1..L` with `g_0 = 0` and $\sum_{l=1}^L g_l = 1$.
  Fixtures pass pre-discretised PMFs directly and do not test the continuous-to-discrete step.
- **Observation delay (`obs_delay_pmf_lag0`)**: lag-0-first PMF on lags `0..L_w-1` with $\sum_{l=0}^{L_w-1} w_l = 1$.
- **Right truncation (`R2`)**: `truncation_pmf_lag0` is renormalised on lags `0..21` so `F_rep(21) = 1.0`.
  Completeness on symptom-onset day $t$ is $F_{\text{rep}}(T - t)$, with $F_{\text{rep}}(0)$ at day $T$.
  Users compute $F_{\text{rep}}(T - t)$ from `data/manifest.json` rather than reading a precomputed column.
- **Tier 1 deterministic convention**: `reference/tier1/<id>.json` evaluates the **deterministic mean recursion** ($I_t = R_t \sum_{l=1}^L g_l I_{t-l}$, $\mu_t = \sum_{l=0}^{L_w-1} w_l I_{t-l}$) from an explicit `seed_history` of length $\max(L_{\text{gi}}, L_w - 1)$ (oldest first) under NB2 ($\text{Var}(Y) = \mu + \mu^2/\phi$).
  Reported `loglik` retains NB2 normalising constants, while `delta_loglik` is the binding check so unnormalised log-targets (such as Stan `_lupmf`) pass directly.
  Stochastic latent-infection models and non-generative two-step methods skip Tier 1 likelihood checks and verify via Tier 2.
- **Two-step window indexing**: trailing-window estimators (such as Cori/EpiEstim with window $\tau$) must re-index estimates to the window midpoint before scoring.
- **Two-step smoothing caveat (`R1`)**: the calibrated two-step deconvolution track (`rl_cori`) passes `66%` across 50 seeds (against `6%` for naive mean-shift) because deconvolution smoothing blunts sharp step changes.
  If a two-step method fails only sharpness on `R1`, confirm that its Tier 1 operator checks pass.
- **Why Tier 2 uses reference-estimator bands**: different valid smoothers (random walk, AR(1), spline, GP, or two-step deconvolution) legitimately produce slightly different finite-sample trajectories.
  Tier 2 therefore checks bands calibrated across multiple valid smoothers rather than a single MLE $\pm k\cdot\text{SE}$.
  Across 50 seeds, `RW1`, `AR(1)`, and `GP` smoothers achieve joint pass rates of at least `90%`.
  On `R1`, `RW2` passes `84%` of seeds due to curvature rounding across the sharp step (see `reference/tier2/R1_step_change_delayed.json`).

## Unified Observable CSV Schema (`data/*.csv`)

`day,dow,observed_cases`

- `day`: integer observation day $1 \dots T$.
- `dow`: day-of-week index `1..7` (`mod1(day, 7)`).
- `observed_cases`: integer count $C_t$.

## Scenarios and Stage 02 Applicability Triggers

| ID | Trigger (locked in Stage 02) | Stream | Primary Failure Modes Caught |
|---|---|---|---|
| `R1_step_change_delayed` | **Mandatory baseline** | Report date ($T=75$) | No delay, naive mean-date shift, naive backward delay subtraction, lag-0 GI indexing (theoretical $\exp(\pm r) \approx \pm 9\%$ plateau bias) |
| `R2_realtime_truncated` | **Real-time or right-truncated reference-date series** | Symptom onset ($T=56$) | Ignored right truncation, reversed truncation CDF $F(t)$ vs $F(T - t)$, plug-in $y_t / F(T - t)$ variance distortion |
| `R3_overdispersed_wave` | **Mandatory for count-data models** | Report date ($T=75$) | Poisson overconfidence, unsmoothed daily $R_t$, swapped NB dispersion parameterisation |
| `R4_dayofweek_reporting` | **Optional: daily series with 7-day periodicity** | Report date ($T=70$) | Unmodelled day-of-week reporting under NB ($\hat\phi$ collapse and lag-7 residual ACF) or Poisson |

## Integrity and Anti-Hacking Rules

Run `shasum -a 256 -c SHA256SUMS` from `skills/rt-estimation/assets/fixtures/` before Stage 03 verification.
Do not inspect `reference/tier2/` until blind fits, generic priors, and the standalone test script are committed in git.
