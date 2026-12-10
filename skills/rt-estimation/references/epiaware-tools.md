# Opt-In EpiAware Julia Tool Mapping

This reference is strictly optional.
The `rt-estimation` skill works with any programming language or statistical package.
Only read or use this guide when the user chooses to implement their model with EpiAware Julia packages.

## Environment Setup

Before installing packages or starting a persistent Julia REPL, invoke the opt-in `julia-workflow` skill if installed (see `https://github.com/EpiAware/skills/tree/main/skills/julia-workflow`) for consent-gated `juliaup`, `--project=.`, and AgentREPL setup.

## EpiAware Package Mapping

| Modelling Task | EpiAware Package | Key Primitives and Notes |
|---|---|---|
| Discrete renewal equation and observation convolution | `ComposableRecurrences.jl` | `Recurrence(gi)` (lag-1-first), `Convolution(w)` (lag-0-first), `growth` / `growth_gain` and `exponential_history` (Euler–Lotka seeding), `Depletion` (finite susceptible pool), `PerStratum` / `Pairwise` (stratified mixing), `TimeVarying` (time-varying delays). Note that `Recurrence(dist; lags)` drops lag 0 without renormalising, so pass an explicitly renormalised lag-1 PMF vector for standard $R_t$ scaling. |
| Discretising continuous GI and observation delays | `CensoredDistributions.jl` | `double_interval_censored` maps continuous delay distributions to daily doubly interval-censored PMFs on `0..D`. Drop lag 0 and renormalise for generation intervals. |
| Composing chained continuous delays | `ConvolvedDistributions.jl` | `convolved(inc_dist, rep_dist)` computes the exact continuous sum of incubation and onset-to-report delays prior to single-step discretisation. |
| Composable probabilistic $R_t$ models in Turing | `ComposableTuringIDModels.jl` | `IDModel`, `Renewal`, `SeedingPath`, `LatentDelay`, `UncertainDelay`, `RightTruncate`, `Ascertainment`, `ascertainment_dayofweek`, `NegativeBinomialError`, `RandomWalk`, `AR`, `HilbertSpaceGP`, `Stratify`, and `Hierarchy`. |
| Upstream delay parameter inference | `DistributionsInference.jl` | Inference helpers for estimating delay distributions before or alongside $R_t$ workflows. |
| Evaluating forward predictive trajectories | `ScoringRules.jl` | Accessed via the standalone `forecast-evaluation` skill for energy (`es`), variogram (`vs`), and `CRPS` scoring on joint sample trajectories. |
