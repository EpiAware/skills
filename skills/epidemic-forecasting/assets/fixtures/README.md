# Canonical Static Fixtures for `epidemic-forecasting`

These static UTF-8 CSV and JSON files verify core multi-horizon probabilistic forecasting behaviour without requiring a Julia or Python runtime.
All fixtures are generated deterministically by `src/fixtures/epidemic_forecasting.jl` using `ComposableRecurrences.jl`, `CensoredDistributions.jl`, and `ScoringRules.jl`.

## Conventions

- **Strict origin cutoff**: Every observable CSV `data/<id>.csv` ends strictly at `day = T_obs` with zero future observations leaked into `data/`.
- **Forecast horizon**: All fixtures evaluate a `28`-day (`4`-week) forward horizon over completed target counts on days `T_obs + 1 .. T_obs + 28`, scored both daily and as `4` weekly totals (`h = 1..4` weeks).
- **Generation interval (`gi_pmf_lag1`)**: Lag-1-first PMF on lags `1..L` with `g_0 = 0` and sum equal to `1`.
- **Observation delay (`obs_delay_pmf_lag0`)**: Lag-0-first PMF on lags `0..L_w - 1` with sum equal to `1`.
- **Right truncation (`F2`)**: `truncation_pmf_lag0` and `truncation_cdf_lag0` are renormalised on lags `0..14` with `F_rep(14) = 1.0`.
  Historical expected counts on days `1..T_obs` are scaled by `F_rep(T_obs - t)`, while forecast targets on days `T_obs + 1 .. T_obs + 28` are completed counts (`F = 1.0`).
- **Tier 1 deterministic check**: `reference/tier1/<id>.json` evaluates off-truth deterministic mean trajectories (`a`, `b`, `c`) across `1..(T_obs + H)` from `seed_history_oldest_first` with binding `delta_loglik` over `1..T_obs`.
  Non-generative time-series models skip Tier 1 and verify via Tier 2.

## Unified Observable CSV Schema (`data/*.csv`)

`day,dow,observed_cases`

- `day`: Integer observation day `1..T_obs`.
- `dow`: Day-of-week index `1..7` (`mod1(day, 7)`).
- `observed_cases`: Integer observed count at origin `T_obs`.

## Scenarios and Stage 2 Triggers

| ID | Trigger (locked in Stage 2) | Stream | Primary Failure Modes Caught |
| :--- | :--- | :--- | :--- |
| `F1_turning_point_widening` | **Mandatory baseline** | Report date (`T_obs = 56`, `H = 28`) | Constant-growth explosion without uncertainty widening, point-plug-in under-coverage at weeks 3 to 4 |
| `F2_realtime_truncated_forecast` | **Real-time right-truncated series** | Symptom onset (`T_obs = 49`, `H = 28`) | Extrapolating incomplete right-edge dip into artificial crash, reversed truncation CDF, median nowcast plug-in |
| `F3_overdispersed_horizons` | **Mandatory for count-data models** | Report date (`T_obs = 56`, `H = 28`) | Poisson under-coverage across weeks 1 to 4, uncoupled independent horizon marginals degrading variogram score |

## Integrity and Anti-Hacking Rules

Run `shasum -a 256 -c SHA256SUMS` from `skills/epidemic-forecasting/assets/fixtures/` before Stage 3 verification.
Do not inspect `reference/tier2/` until blind Stage 3 forecasts and the standalone test script are committed in git.
