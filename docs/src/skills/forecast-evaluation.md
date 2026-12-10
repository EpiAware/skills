# [Forecast Evaluation](@id skill-forecast-evaluation)

The `forecast-evaluation` skill guides visual criticism, proper probabilistic scoring, and calibration checks for epidemic forecasts and nowcasts.
It runs standalone or via handoff from `epidemic-forecasting`, `growth-rate-estimation`, `rt-estimation`, and `nowcasting`.

## Methodological Grounding

The workflow pairs mandatory visual checks with multivariate scoring, collective relative scoring (Pohle et al. 2026, `arXiv:2612.07524`), and forecaster's-dilemma safeguards (Lerch et al. 2017).

- **Stage 1 (Scope and truth audit)** locks model-independent truth targets (matured counts or a fixed evaluation vintage) and checks data-vintage discipline.
- **Stage 2 (Mandatory visual criticism)** plots natural and `log(y + 1)` predictive fans and sample trajectories against both as-of-origin and matured observations, faceted by horizon, location, and origin-defined phase.
- **Stage 3 (Canonical verification)** validates scoring kernels on fixture `E0` (Tier 1) and checks trajectory correlation, collective relative scores, calibration, and vintage discipline across `E1`–`E3` plus algebraic self-checks (Tier 2).
- **Stage 4 (Score and compare)** reports joint energy score (`es`), variogram score (`vs`), and marginal `crps` or `wis` together on natural and `log(y + 1)` scales with paired block bootstraps over forecast origins.
- **Stage 5 (Reporting and handoff)** completes the evaluation checklist and archives matched-target score tables and calibration figures.

## Key Pitfalls Guarded

- Averaging pointwise score ratios instead of averaging scores first and normalising second (hub pairwise-tournament ratios of means are valid).
- Scoring joint trajectory ensembles with marginal `crps` or `wis` alone, missing temporal or spatial correlation errors.
- Slicing scores by epidemic phases defined from realised outcomes (the forecaster's dilemma).
- Scoring against model-dependent interim targets or mixing unmatched target sets across models.
- Ignoring discrete-count non-uniformity when computing PIT histograms (use Czado et al. non-randomised PIT and Funk et al. 2019 bias).

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for implementation or an optional cross-check, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
