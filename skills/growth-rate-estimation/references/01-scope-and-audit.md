# Stage 1: Scope and Data Audit

Establish what epidemic trajectory the user wants to summarise before choosing a smoother or growth estimator.
Record every audit decision in `growth-rate-analysis-log.md`.

## 1. Confirm Estimand and Time Axis

- Clarify whether the primary estimand is instantaneous exponential growth rate `r(t)` in per-day natural-log units, doubling or halving time `ln(2) / r(t)`, or converted reproduction number `R(t)`.
- Explain when `r(t)` is preferable to `R(t)` as a generation-interval-free summary of epidemic speed, following [Parag, Thompson, and Donnelly (2022)](https://doi.org/10.1111/rssa.12867) and [Pellis et al. (2022)](https://doi.org/10.1111/rssa.12955).
- Verify whether counts are indexed by infection, symptom onset, specimen collection, hospitalisation, or report date, and note any shift relative to infection time.
- Confirm whether the time grid is uniform daily or weekly, and check for zero counts, missing dates, or batch-reporting spikes.

## 2. Audit Observation Biases and Completeness

- Check whether the series reaches the current date under real-time reporting delays.
- If recent days are right-truncated, require an explicit completeness curve `F_t`, nowcasted posterior draws from [nowcasting](https://github.com/EpiAware/skills/tree/main/skills/nowcasting), or a justified truncation cutoff before fitting.
- Check for day-of-week reporting cycles, holiday drops, testing denominator shifts, or case-definition changes that create spurious swings in apparent `r(t)`.
- Inspect variance-to-mean ratios across locally stable windows to test for overdispersion before assuming a Poisson likelihood.

## 3. Audit Upstream Generation-Interval Inputs

- Determine whether the user intends to convert `r(t)` to `R(t)` via discrete Wallinga and Lipsitch moment-generating-function inversion.
- If conversion is requested, inspect the generation-interval source from [transmission-pairs](https://github.com/EpiAware/skills/tree/main/skills/transmission-pairs) or [delay-distribution](https://github.com/EpiAware/skills/tree/main/skills/delay-distribution).
- Reject direct substitution of a wider-variance serial interval without documenting the resulting attenuation bias at high `|r(t)|`.
- Confirm 1-indexed positive-lag support (`g_0 = 0`, lags `1..L` summing to 1) and whether posterior PMF draws are available for uncertainty propagation.

## 4. Log Stage 1 Exit Gate

- Write the audited data summary, completeness strategy, overdispersion check, and conversion scope to `growth-rate-analysis-log.md`.
- Proceed to `references/02-specification-and-scaling.md` only after the user confirms any ambiguous time axis or truncation choice.
