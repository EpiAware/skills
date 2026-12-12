# Upstream and Downstream Handoff Contracts

## 1. Upstream: `delay-distribution` Stage 5 to `nowcasting`

When consuming an observation delay estimate from `delay-distribution` Stage 5:
- Require 0-indexed delay masses (`d = 0, 1, ..., D`, `D + 1` classes), explicit truncation bound `D`, and posterior parameter or PMF draws.

- **Avoid double-counting data**: never estimate a reporting delay from a linelist and then re-estimate the delay from a reporting triangle built from the same cases.

- Choose one data source, or use a delay estimated from an independent historical cohort strictly as an informative prior.

## 2. Downstream: `nowcasting` Stage 5 to `rt-estimation`

### Required Export Schema

Export both a full joint draw table and a quantile summary table with companion metadata (`cutoff_date`, `max_delay_D`, `estimand`, `delay_indexing`, `model_version`).
- **Joint draws CSV**: `draw_id,reference_date,count` (plus `stratum` when stratified), preserving cross-day correlation within each `draw_id`.

- **Quantile summary CSV**: `reference_date,quantile,value` covering the standard 9-point grid `0.01, 0.025, 0.05, 0.25, 0.5, 0.75, 0.95, 0.975, 0.99`, alongside `observed_to_date`.

- **Completeness summary (optional, for Route 2)**: `draw_id,reference_date,completeness` giving $F_t = \sum_{d=0}^{\min(D, T-t)} w_{t,d}$.

### Valid Handoff Routes into `rt-estimation`

**Pitfall to avoid**: never pass only the nowcast median into `rt-estimation` as fixed observed data. Fitting $R_t$ to the nowcast median discards reporting uncertainty precisely at the right edge, causing severe overconfidence in recent $R_t$.

Use one of three valid routes instead:
1. **Joint model**: fit the renewal process and reporting-triangle delay model simultaneously in one likelihood ([Lison et al. 2024](https://doi.org/10.1371/journal.pcbi.1012021)).

2. **Completeness inside the $R_t$ likelihood**: pass observed-to-date counts $N_t^{\text{obs}}$ together with reporting completeness $F_t$ (and its uncertainty) directly into the $R_t$ observation likelihood, matching `rt-estimation` fixture `R2`.

3. **Propagation across nowcast draws**: refit or importance-weight the $R_t$ model across a sample of full joint nowcast draws `draw_id`, pooling the resulting $R_t$ posterior draws.

**Double-correction warning**: if `rt-estimation` already applies right-truncation completeness or convolves the same reporting delay, do not also feed pre-nowcasted counts into that truncated likelihood.

## 3. Downstream: `nowcasting` Stage 4/5 to `forecast-evaluation`

Hand off retrospective multi-vintage nowcast draw tables (`origin_date, reference_date, horizon, draw_id, value`, plus `stratum` if present) alongside a model-independent truth table. Define truth either as matured counts after a fixed `truth_delay` or as counts observed at a single declared later evaluation vintage. Do not define truth through each model's own delay distribution, which breaks scoring propriety.
