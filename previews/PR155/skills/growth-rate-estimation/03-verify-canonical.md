# Stage 3: Canonical Verification

Requires `## Stage 2` logged in `growth-rate-analysis-log.md`. Verify the user's chosen estimator implementation on static fixtures before touching real surveillance data. Never read files under `assets/fixtures/reference/tier2/` until after committing blind estimates to `growth-rate-analysis-log.md`.

## 1. Check Fixture Integrity
- Run `shasum -a 256 -c SHA256SUMS` inside `skills/growth-rate-estimation/assets/fixtures/` and confirm the `SHA256SUMS` digest matches the value pinned in `SKILL.md`.

- Read `assets/fixtures/data/manifest.json` to inspect column schemas and fixture triggers.

## 2. Tier 1 Off-Truth Operator Checks
- Compare your implementation against `assets/fixtures/reference/tier1/tier1_checks.json`.

- Verify that your discrete Wallinga and Lipsitch function returns `1.0` at `r = 0`, matches the toy PMF values at `r = 0.10` and `r = -0.05`, and uses 1-indexed lags (`l = 1..L`).

- Verify that your doubling-time helper matches `ln(2) / 0.10` and handles intervals spanning zero cleanly without returning broken intervals across `+-Inf`.

- Verify that your NB2 log-likelihood difference matches the Tier 1 toy delta to numerical tolerance.

- Verify that your renewal-to-growth transform matches `renewal_growth_operator_toy` exact `r_t = log(I_t / I_{t-1})` values if deriving `r(t)` from a latent renewal model.

- Optionally, if your renewal likelihood exposes gradients, confirm `grad_loglik` on `renewal_growth_operator_toy` (ordered by `grad_param_names`) matches within `rtol <= 1e-4`.

## 3. Tier 2 Canonical Fixtures
- Select fixtures from `assets/fixtures/data/` matching the Stage 1 scope, always including mandatory baseline `G1`:
    - `G1_overdispersed_changing_growth.csv` (mandatory) checks time-varying `r(t)` recovery and calibrated 95% intervals under NB2 overdispersion.

    - `G2_realtime_truncated_growth.csv` (real-time cutoff) checks completeness-adjusted recovery of positive recent growth against right-truncation collapse.

    - `G3_wallinga_lipsitch_conversion.csv` and `G3_gi_pmf.csv` (when converting `r` to `R`) check exact discrete moment-generating-function inversion against continuous Gamma, serial-interval substitution, and lag-0 controls.

- Fit your estimator blindly to each selected CSV, commit your estimates in `growth-rate-analysis-log.md`, and then compare against the matching JSON in `assets/fixtures/reference/tier2/`.

- Both direct NB2 smoothers and renewal-derived estimators using the discrete PMFs in `data/manifest.json` are benchmarked in `reference/tier2/`.

- Confirm your estimator stays inside `acceptance_bands` and clearly outperforms the documented negative controls, fixing any failure and re-running before Stage 4.

Log `## Stage 3` in `growth-rate-analysis-log.md`: checksum verification, Tier 1 agreement, blind Tier 2 estimates committed before reveal, post-reveal pass status, and passing commit SHA.
