# Downstream Generation-Interval Handoff Contract

Export generation-interval outputs in plain JSON and CSV so `rt-estimation` and `growth-rate-estimation` consume them without language coupling.

## 1. Required Metadata File (`gi-handoff.json`)

Include the following fields matching the `rt-estimation` input contract:
- `gi_source`: one of `infection_time_pairs`, `joint_si_incubation_deconvolution`, `literature`, or `SI_proxy_with_variance_caveat`.

- `estimand_type`: one of `intrinsic_gi`, `forward_realised_gi`, `backward_realised_gi`, or `serial_interval_proxy`.

- `family` and `parameterisation`: distribution family plus explicit parameter definitions (e.g. Gamma `shape` and `scale`, plus `rate = 1 / scale`).

- `D_gen`: maximum discrete integer lag $L$ in the model time unit.

- `g0`: explicitly `0.0` (the `rt-estimation` renewal model assumes zero same-day generation mass).

- `lag0_convention`: default is `left_truncate_lag1_renormalise` (`p[2:end] / sum(p[2:end])` after daily double interval censoring on `0..D_gen`); declare explicitly if lag-0 mass was shifted or folded into lag `1`.

- `gi_pmf_lag1`: probability vector `g[1..D_gen]` on integer lags `1..D_gen` with $\sum_{l=1}^{D_{\text{gen}}} g_l = 1.0$.

- `presymptomatic_fraction`: estimated `P(GI < IP_1)` (or `P(SI < 0)` proxy) with 95% uncertainty interval.

- `high_confidence_sensitivity_note`: concise comparison of full-cluster versus high-confidence-pair estimates when ambiguous infectors existed.

## 2. Uncertainty Export (`gi-posterior-draws.csv`)

Export joint parameter draws (Bayesian posterior draws or frequentist parametric bootstrap draws) so downstream `rt-estimation` propagates `GI` uncertainty rather than plugging in a single fixed PMF.

Required columns:

`draw_id,param_1,param_2,gi_mean,gi_sd,gi_q50,gi_q95,presymptomatic_fraction`
