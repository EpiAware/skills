# Stage 4: Scoring, Calibration, and Model Comparison

Prerequisite: passing `## Stage 3` in `evaluation-analysis-log.md` across `E0`–`E4` and all seven property checks.
Apply the verified evaluation module to the real forecasts and nowcasts using the exact definitions in [scoring-guide.md](scoring-guide.md).

## Steps

1. **Score joint trajectories first.**
   When joint sample trajectories exist across horizons or locations, report energy score `es`, variogram score `vs` (`p = 0.5`), cumulative or spatial-sum `crps`, and marginal `crps` together.
   When only quantiles are available, compute `WIS` and its overprediction, underprediction, and dispersion decomposition.
2. **Pair natural and `log(y + 1)` scales ([Bosse et al. 2023](https://doi.org/10.1371/journal.pcbi.1011393)).**
   Apply `log1p` to both predictions and observations before scoring.
   Never take `log(score)`.
3. **Compute collective relative scores only ([Pohle, Resin, Lerch & Bracher 2026](https://arxiv.org/abs/2612.07524)).**
   Compute $\bar{S}(m) / \bar{S}(b)$ on strictly matched target sets $\mathcal{T}_m \cap \mathcal{T}_b$, never averaging pointwise score ratios.
   Report matched target count `n` beside every relative score and separate partial-submission models.
   Require complex models to beat (`< 1.0`) the declared baseline, defaulting to closed-form conjugate Gamma–Poisson or Negative-Binomial (nowcasting and $R_t$) or constant-$R_\tau$ continuation (forecasting) when unspecified.
4. **Avoid the forecaster's dilemma ([Lerch et al. 2017](https://doi.org/10.1214/16-STS588)).**
   Slice scores only by horizon, location, and origin-time or pre-specified calendar strata, never by realised outcomes.
   Use threshold-weighted scores (`twcrps`, `twes`, `twvs`) when extremes are the focus.
5. **Quantify score uncertainty and calibration.**
   Use the fair estimator for `crps` and `es` whenever ensemble size `m` differs across models.
   Evaluate paired per-target score differences with a block bootstrap over forecast origins before claiming one model beats another.
   Report 50% and 90% central coverage, Funk discrete bias, and Czado deterministic non-randomised PIT histograms.
   Plot score trajectories directly above the epidemic curve to link error spikes to turning points.
6. **Check algorithmic and statistical scaling.**
   Skip wall-clock benchmarks.
   Verify pairwise `es` and `crps` scale $O(m^2)$ per target (sorted univariate EDF `crps` scales $O(m \log m)$) and `vs` scales $O(d^2 m)$ across joint dimension `d`.
   State whether `d` covers per-location horizons (`d = H`) alongside a joint multi-location vector (`d = S` or `S * H`), and flag sparse strata via `n`.

Log `## Stage 4` in `evaluation-analysis-log.md` with dual-scale score tables, collective relative scores and matched `n`, block-bootstrapped paired differences, calibration metrics, and scaling notes, then open [05-report-and-handoff.md](05-report-and-handoff.md).
