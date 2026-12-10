# Nowcasting Canonical Reporting-Triangle Fixtures

These static CSV and JSON files provide deterministic, language-neutral verification for real-time nowcasting implementations with zero Julia or Python runtime dependency for skill users.

## File Layout

- `data/manifest.json`: observable sampling metadata and conventions (zero ground truth).
- `data/N1_stationary_overdispersed.csv`: mandatory baseline (growing epidemic, stationary delay, overdispersed counts).
- `data/N2_report_day_of_week.csv`: report-date calendar effect (weekend reporting dip, Sunday cutoff).
- `data/N3_time_varying_delay.csv`: time-varying delay (reporting slowdown / backlog).
- `reference/tier1/tier1_checks.json`: off-truth completeness, exact conjugate Gamma–Poisson quantiles, 5x4 conditioned delay-ratio identity, and observed-triangle $\Delta\ell$ checks (zero fixture truth leaked).
- `reference/tier2/*.json`: held-out completed counts, pre-computed stationary conjugate baseline predictions and `ScoringRules.jl` scores (`es`, `vs`, `crps`, `wis` on natural and `log1p` scales), reference benchmarks, collective relative score gates, and negative controls.
  Inspect `reference/tier2/` only after your blind commit.
- `SHA256SUMS`: SHA-256 checksums for all fixture files (`shasum -a 256 -c SHA256SUMS`).

## Unified CSV Schema and Conventions

Every CSV under `data/` uses four columns: `reference_date,report_date,delay,count`.

- `delay = report_date - reference_date` uses 0-indexed integer days (`0, 1, ..., D`, spanning `D + 1` delay classes where `D = 14` means 15 delay classes `0..14`).
- Calendar dates follow ISO 8601 starting on Monday `2024-01-01` (weekday `1 = Monday` through `7 = Sunday`).
- Every observed cell with `reference_date + delay <= cutoff_date` is explicitly present, including zero counts.
- Unobserved future cells (`reference_date + delay > cutoff_date`) are omitted.
- Generating delay distributions are truncated and renormalised on `[0, D]`, so the declared target estimand $N_t = \sum_{d=0}^{D} n_{t,d}$ matches the generating process with zero tail mass beyond `D`.

## Verification Rules

1. Verify file integrity with `shasum -a 256 -c SHA256SUMS` before testing.
2. Run Tier 1 checks from `reference/tier1/tier1_checks.json` first, where all evaluation points are off-truth.
   Purely empirical methods run Tier 1a and skip Tier 1b.
   Total-NB times multinomial models run Poisson Tier 1b and skip cell-wise NB2 Tier 1b.
3. Fit your unmodified nowcast implementation blindly to all triggered CSVs in `data/` and commit your test script, priors, and outputs to `nowcast-analysis-log.md` and git before opening `reference/tier2/`.
4. Verify all four Tier 2 hard criteria (monotonicity, mean WIS, covered-days count plus 90% interval width range, and active-window relative bias plus mean implied completeness error, plus explicit completeness error when $F_s$ is exposed).

## Multi-Paradigm Calibration

Maintainers can reproduce the 50-seed multi-paradigm calibration (empirical conditioned delay ratios, non-parametric GAM/NB, joint parametric/hazard NB, and negative controls) and Bayesian NUTS (`Wren.jl`) checks using `dev/calibration/nowcasting.jl` with `dev/calibration/Project.toml`.
