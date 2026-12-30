# Handoff Contracts for Growth-Rate Estimation

Explicit file contracts let `growth-rate-estimation` consume upstream delay, generation-interval, and nowcast artefacts and export clean outputs to downstream skills without coupling software implementations.

## Upstream Inputs Consumed

### 1. Generation Interval from `transmission-pairs` or `delay-distribution`
- Expected JSON contract (`gi-handoff.json` from [transmission-pairs](https://github.com/EpiAware/skills/tree/main/skills/transmission-pairs) or equivalent export from [delay-distribution](https://github.com/EpiAware/skills/tree/main/skills/delay-distribution)):
    - `g0`: must be `0.0` (these skills assume no same-day infections).

    - `gi_pmf_lag1`: numeric vector `[g_1, ..., g_L]` summing to `1.0` over integer lags `1..L`.

    - `D_gen`: integer maximum generation-interval lag `L`.

    - Optional `gi_pmf_draws`: `M x L` matrix of posterior PMF draws for joint uncertainty propagation in Wallinga and Lipsitch conversion.

- Never consume a serial-interval PMF labelled with negative lags or unadjusted incubation-period variance as a drop-in generation interval.

### 2. Right-Truncation Completeness or Completed Counts from `nowcasting`
- Completeness-curve CSV (`date, completeness_F`) with `0 < F_t <= 1` on the exact date grid of observed counts, applied multiplicatively inside expected incidence `mu_t * F_t`.

- Alternatively, posterior completed-count draw table (`draw_id, date, completed_cases`) from [nowcasting](https://github.com/EpiAware/skills/tree/main/skills/nowcasting), fitted across draws and pooled into mixture posterior draws of `r(t)`.

## Downstream Outputs Exported

### 1. Growth-Rate Summary Table (`growth-rate-summary.csv`)
- Required columns: `date`, `time_unit` (`day` or `week`), `r_median`, `r_q025`, `r_q25`, `r_q75`, `r_q975`, `prob_r_gt_0`, `doubling_time_median` (empty/NA whenever `r_q025 <= 0 <= r_q975`), `is_right_truncated`.

- Optional conversion columns when a verified generation interval is supplied: `R_median`, `R_q025`, `R_q975`, `prob_R_gt_1`, `gi_source`.

### 2. Growth-Rate Posterior Draws (`growth-rate-draws.csv`)
- Required columns: `draw_id`, `date`, `r_draw`, `expected_cases`, and optional `R_draw`.

- Downstream consumers in [rt-estimation](https://github.com/EpiAware/skills/tree/main/skills/rt-estimation) (for cross-checking renewal trends) and [forecast-evaluation](https://github.com/EpiAware/skills/tree/main/skills/forecast-evaluation) (for scoring projected counts) read this draw table directly without re-running the smoother.
