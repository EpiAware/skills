# Downstream Handoff Contract (`rt-estimation`, `nowcasting`, and `severity-estimation`)

Export delay outputs in plain JSON and CSV so downstream `rt-estimation`, `nowcasting`, and `severity-estimation` pipelines consume them unambiguously without language coupling.

## 1. Required Metadata File (`delay-handoff.json`)

Include the following fields:
- `estimand`: exact delay name (e.g. `incubation_period`, `serial_interval`, `onset_to_report`, `generation_interval`).

- `gi_source` (with optional `source_gi_note` for free-text caveats): one of `infection_time_pairs`, `literature`, or `SI_proxy_with_variance_caveat` when handing off to `rt-estimation`. Note that a serial interval has larger variance than the generation interval and may allow negative values.

- `family` and `parameterisation`: distribution family plus explicit parameter definitions (e.g. Gamma `shape` + `scale` AND `rate = 1/scale`).

- `truncation_bound_D`: finite maximum discrete lag $D$ used for PMF normalisation (mapped to `D_gen`, `D_obs`, or `D_trunc` in `rt-estimation`).

- `indexing_convention`:
    - `0_indexed_observation_pmf`: lags `0, 1, ..., D` (`p[0]` = same-day probability), required for infection-to-onset, onset-to-report, onset-to-death, onset-to-recovery, and nowcasting reporting delays.

    - `1_indexed_generation_time_pmf` covers lags `1, 2, ..., D` with zero day-0 mass (`p[0] = 0`) as the `rt-estimation` renewal model assumes. Left-truncate at lag 1 and renormalise by default, or declare if lag-0 mass was shifted or folded into lag 1.

- `discretisation_method`: state how continuous parameters were mapped to discrete daily bins (double-interval-censored convolution `primary_censored |> truncated(upper=D) |> interval_censored(1.0)` preferred over single-censored CDF differences).

- `completeness_cdf` (consumed as `truncation_cdf_lag0` in `rt-estimation`): cumulative sum `F(d) = sum_{k=0}^{d} p[k]` for $d = 0, \dots, D$ (`F(D) = 1.0`), used by real-time right-truncated `rt-estimation` and `nowcasting`.

- `nowcasting_double_counting_warning` warns against using a linelist-estimated reporting delay as a fixed PMF while re-estimating the delay from the triangle on the same cases. Choose one data source, or pass the linelist posterior as an informative prior.

## 2. Uncertainty Export (`delay-posterior-draws.csv` or Covariance JSON)
- **Bayesian models**: export joint posterior parameter draws (`draw_id, param_1, param_2, mean, sd, q50, q95`) preserving parameter covariance, so downstream models can propagate delay uncertainty across draws rather than conditioning on a single fixed PMF.

- **Frequentist models**: export the MLE parameter vector and asymptotic covariance matrix (or parametric bootstrap parameter draws) in matching columns.
