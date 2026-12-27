# Epidemic Forecasting Pitfalls

Concrete failure modes observed across real-time infectious disease forecasting pipelines.

## 1. Constant-Growth Extrapolation Without Widening
- Projecting a fixed pre-origin growth rate or constant `R_t` forward without latent process innovation produces exponential blow-ups and razor-thin intervals at 3 to 4 week horizons.

- Always propagate stochastic forward dynamics (such as damped AR(1) or random-walk `log R_t`) so predictive interval widths widen appropriately with horizon (`F1`).

## 2. Extrapolating Incomplete Right-Truncated Counts
- Recent reference-date counts near `origin_date` appear artificially depressed before delayed reports arrive.

- Extrapolating raw observed-to-date counts without right-truncation completeness or upstream `nowcasting` draws mistakes reporting lag for an epidemic crash (`F2`).

- Plugging in only the nowcast point median as fixed observed data discards right-edge uncertainty and causes severe short-horizon under-coverage.

## 3. Ignoring Observation Overdispersion
- Surveillance counts carry substantial extra-Poisson variance from reporting noise, clustering, and batching.

- Using a Poisson observation model creates overly narrow forecast intervals and severe under-coverage across horizons 1 to 4 weeks (`F3`).

## 4. Marginal-Only Quantiles Without Trajectory Coupling
- Exporting only marginal per-horizon quantiles or shuffling sample indices independently across horizons destroys cross-horizon and cross-location covariance.

- Uncoupled draws misrepresent cumulative multi-week totals and fail multivariate energy and variogram scores (`F3`).

## 5. Vintage Leakage and Tail Blow-Ups
- Filtering historical counts by `reference_date <= origin_date` on a revised table leaks future reporting revisions into past origins.

- Always filter on `data_vintage_used <= origin_date`.

- Single mechanistic models can suffer extreme upper-tail blow-ups under unstable growth; median multi-model ensembles dampen single-model tail excursions better than linear pools.
