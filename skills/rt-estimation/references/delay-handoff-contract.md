# Upstream Delay/Nowcast Contract and Stage 05 Export Format

## 1. Consuming Upstream `transmission-pairs` and `delay-distribution` Outputs

Consume generation-interval PMFs and draws (`gi-handoff.json` and `gi-posterior-draws.csv`) from `transmission-pairs` Stage 05 when infection or transmission-pair data exist.
Consume observable clinical or surveillance delays (incubation period, onset-to-hospitalisation, or onset-to-report) from `delay-distribution` Stage 05.

### Generation Interval Input

Record these fields in `rt-analysis-log.md` during Stage 01:

- `gi_source`: one of `literature`, `SI_proxy_with_variance_caveat`, or `infection_time_pairs`.
- `gi_pmf_lag1`: probability vector `g[1..L]` on integer lags `1..L` with `g_0 = 0` and $\sum_{l=1}^L g_l = 1$.
- `D_gen`: maximum lag $L$ in the model time unit (matching `delay-distribution` `truncation_bound_D`).
- `lag0_convention`: default contract is **left-truncate at lag 1 and renormalise** (`p[2:end] / sum(p[2:end])` after double-interval censoring on `0..L`).
  State explicitly if an alternative convention is used (shifting all lags by `+1` or folding lag-0 mass into lag `1`).
  Note that Stage 03 fixtures supply pre-discretised PMFs directly and do not test the discretisation step.
- `gi_draws_csv` (optional): posterior parameter draws from `delay-distribution` Stage 05 for Stage 04 uncertainty propagation.

### Infection-to-Observation Delay Input

- `obs_delay_pmf_lag0`: probability vector `w[0..L_w-1]` on integer lags `0..L_w-1` with $w_0 \ge 0$ and $\sum_{l=0}^{L_w-1} w_l = 1$.
- `D_obs`: maximum lag $L_w - 1$ (matching `delay-distribution` `truncation_bound_D`).
- **Composed delays** (e.g. incubation plus onset-to-report): prefer convolving continuous component distributions before discretising once over chaining two already-discretised PMFs, and document which convention was used.
- `obs_delay_draws_csv` (optional): posterior parameter draws for Stage 04 uncertainty propagation.

### Right-Truncation or Nowcast Input (Reference-Date Streams Only)

When counts are indexed by symptom onset or specimen date near cutoff $T$, use one of three valid routes:

1. **Joint nowcast and $R_t$ model**: estimate reporting delays and $R_t$ simultaneously from the reporting triangle.
2. **Completeness inside the $R_t$ likelihood** (tested by `R2`): consume `truncation_pmf_lag0` / `truncation_cdf_lag0` (matching `delay-distribution` `completeness_cdf`, $F_{\text{rep}}(d) = \sum_{k=0}^{d} p_k$, renormalised at `D_trunc` so $F_{\text{rep}}(D_{\text{trunc}}) = 1.0$) and its uncertainty, setting $\mathbb{E}[C_t^{\text{obs}}] = F_{\text{rep}}(T - t)\,\mu_t$ with $F_{\text{rep}}(0)$ at day $T$.
3. **Propagate `nowcasting` Stage 05 posterior draws**: refit or importance-weight the $R_t$ model across completed-count posterior draws (`nowcast_draws_csv`).

Never fit $R_t$ to the nowcast median alone (this is severely overconfident at the right edge).
Never double-correct by applying both upstream nowcasting and right-truncation completeness $F_{\text{rep}}(T - t)$.

## 2. Stage 05 Export Contract (`rt_posterior.csv`)

All exported dates and indices correspond to **infection day** $t$ (never shifted report day).

Required columns:

`day_or_date,rt_q01,rt_q025,rt_q05,rt_q25,rt_q50,rt_q75,rt_q95,rt_q975,rt_q99,prob_rt_gt_1,infections_q50,infections_q025,infections_q975`

Optional columns:

`growth_rate_q50,growth_rate_q025,growth_rate_q975,is_right_edge`

When handing off forward incidence projections to `forecast-evaluation`, also export joint posterior predictive trajectories (`predicted_cases_draws.csv` with columns `draw_id,day_or_date,predicted_cases`) so multivariate energy and variogram scores evaluate full trajectory correlation.
