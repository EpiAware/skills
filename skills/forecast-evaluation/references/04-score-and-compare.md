---
stage: 4
requires: evaluation-analysis-log.md#stage-3
produces: evaluation-analysis-log.md#stage-4
next: references/05-report-and-handoff.md
---

# Stage 4: Scoring, Calibration, and Model Comparison

Apply the verified evaluation module to the real forecasts and nowcasts.
Consult [references/scoring-guide.md](scoring-guide.md) for formulae and citations.

## Entry Gate

Confirm Stage 3 passed all `E0`–`E3` and property checks in `evaluation-analysis-log.md`.

## Steps

1. **Score joint trajectories first.**
   When joint sample trajectories exist across horizons or locations, compute the energy score `es` paired with the variogram score `vs` (`p = 0.5`) and cumulative or spatial-sum `crps`.
   Report `es`, `vs`, and marginal `crps` together because `es` is strictly proper yet dominated by marginals, whereas `vs` detects correlation strongly yet is blind to common shifts.
   When only quantiles are available, compute `WIS` and its overprediction, underprediction, and dispersion decomposition.
2. **Pair natural and `log(y + 1)` scales (Bosse et al. 2023).**
   Apply `log1p` to both predictions and observations before scoring.
   Never take `log(score)`.
3. **Compute collective relative scores only (Pohle, Resin, Lerch & Bracher 2026, `arXiv:2612.07524`).**
   Compute $\bar{S}(m) / \bar{S}(b)$ strictly on the matched target intersection $\mathcal{T}_m \cap \mathcal{T}_b$.
   Never take arithmetic or geometric means of pointwise score ratios $S(m_i, y_i) / S(b_i, y_i)$.
   Hub pairwise-tournament relative skill (geometric mean, across comparators, of ratios of mean scores on overlapping sets) also averages first and remains valid.
   Report matched target count `n` beside every relative score and separate partial-submission models.
   Apply an "earn your complexity" gate requiring complex models to beat (`< 1.0`) the declared baseline, defaulting to conjugate Gamma–Poisson or Negative-Binomial or constant-`R_tau` continuation when unspecified.
4. **Avoid the forecaster's dilemma (Lerch et al. 2017).**
   Slice scores by horizon, location, and strata defined strictly from origin-time information or a pre-specified calendar rule.
   Never slice proper scores by realised outcomes such as realised peaks.
   Use threshold-weighted scores (`twcrps`, `twes`, `twvs`) when extremes are the focus.
5. **Quantify score uncertainty and calibration.**
   Use the fair estimator for `crps` and `es` whenever ensemble size `m` differs across models.
   Because score differences correlate across horizons, locations, and origins, evaluate paired per-target differences with a block bootstrap over forecast origins before claiming one model beats another.
   Report 50% and 90% central coverage, Funk et al. (2019) discrete bias, and Czado et al. (2009) deterministic non-randomised PIT histograms.
   Plot score trajectories directly above the epidemic curve to link error spikes to turning points.
6. **Check algorithmic and statistical scaling (no wall-clock benchmarks).**
   Pairwise `es` and `crps` scale $O(m^2)$ per target (sorted univariate EDF `crps` scales $O(m \log m)$), and `vs` scales $O(d^2 m)$ across joint dimension `d`.
   State explicitly whether `d` covers per-location horizons (`d = H`) alongside a joint multi-location vector (`d = S` or `S * H`), and flag sparse strata by reporting `n`.
   If the user agrees to an optional implementation cross-check on real data, compare scores against an EpiAware Julia implementation via the `epiaware-packages` skill (or [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Exit Gate

Append summary score tables (both scales), collective relative scores with matched `n`, block-bootstrapped paired differences, calibration metrics, and scaling notes to `evaluation-analysis-log.md`.
Proceed to [references/05-report-and-handoff.md](05-report-and-handoff.md).
