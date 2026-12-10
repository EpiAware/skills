# [Regenerating and Verifying Fixtures](@id fixtures-generators)

`EpiAwareSkills` keeps all deterministic fixture generators inside `src/fixtures/` so every committed CSV, JSON, and `SHA256SUMS` file is reproducible and checked in CI.

## Generator Entry Points

Each domain generator lives in its own submodule included by `EpiAwareSkills`.

| Skill | Source file | Generator entry point |
| :--- | :--- | :--- |
| `linelist-data-audit` | `src/fixtures/linelist_data_audit.jl` | `EpiAwareSkills.LinelistDataAuditFixtures.generate_linelist_data_audit_fixtures` |
| `delay-distribution` | `src/fixtures/delay_distribution.jl` | `EpiAwareSkills.DelayDistributionFixtures.generate_delay_fixtures` |
| `growth-rate-estimation` | `src/fixtures/growth_rate_estimation.jl` | `EpiAwareSkills.GrowthRateEstimationFixtures.generate_growth_rate_fixtures` |
| `rt-estimation` | `src/fixtures/rt_estimation.jl` | `EpiAwareSkills.RtEstimationFixtures.generate_rt_fixtures` |
| `nowcasting` | `src/fixtures/nowcasting.jl` | `EpiAwareSkills.NowcastingFixtures.generate_nowcasting_fixtures` |
| `epidemic-forecasting` | `src/fixtures/epidemic_forecasting.jl` | `EpiAwareSkills.EpidemicForecastingFixtures.generate_epidemic_forecasting_fixtures` |
| `forecast-evaluation` | `src/fixtures/forecast_evaluation.jl` | `EpiAwareSkills.ForecastEvaluationFixtures.generate_forecast_evaluation_fixtures` |
| `transmission-pairs` | `src/fixtures/transmission_pairs.jl` | `EpiAwareSkills.TransmissionPairsFixtures.generate_transmission_pairs_fixtures` |
| `severity-estimation` | `src/fixtures/severity_estimation.jl` | `EpiAwareSkills.SeverityEstimationFixtures.generate_severity_estimation_fixtures` |

Every generator writes deterministic outputs from fixed seeds and regenerates `SHA256SUMS` via [`write_sha256sums`](@ref).

## Running Parity and Lint Checks

Run the full package test suite to verify fixture regeneration parity, checksums, truth-leak absence, prose rules, and Julia QA checks in one command.

```julia
using Pkg
Pkg.test()
```

All fixture parity, checksum, truth-leak, prose, and Julia quality test suites execute offline in a single run.

Run repository linting or checksum checks directly during development.

```julia
using EpiAwareSkills

res = lint_skills_repo()
(; ok = res.ok, errors = length(res.errors), skills = length(res.checked_skills))
```

The returned named tuple surfaces any lint errors alongside the total count of validated skills.

When updating a fixture generator, re-run the matching generator (or `dev/rotate_seeds.jl` for seed rotation), update the pinned `SHA256SUMS` digest in that skill's `SKILL.md`, format with Runic, and run `Pkg.test()` before committing.

## Calibration Scripts

Non-CI calibration scripts live under `dev/calibration/` and are not executed during `Pkg.test()`.
Use `dev/calibration/delay_distribution.jl` with its isolated `dev/calibration/Project.toml` environment (`Wren.jl` NUTS) to reproduce Bayesian tolerance calibration across `C1`–`C4`, `F1e`, and `F5`.
Use `dev/calibration/nowcasting.jl` with `dev/calibration/Project.toml` to reproduce the 50-seed multi-paradigm calibration and `Wren.jl` Bayesian NUTS checks across `N1`–`N3`.
Use `dev/calibration/rt_estimation.jl` to reproduce multi-seed smoother calibration for `rt-estimation`.

## Fixture Generator Submodules

```@docs
EpiAwareSkills.LinelistDataAuditFixtures
EpiAwareSkills.LinelistDataAuditFixtures.generate_linelist_data_audit_fixtures
EpiAwareSkills.DelayDistributionFixtures
EpiAwareSkills.DelayDistributionFixtures.generate_delay_fixtures
EpiAwareSkills.GrowthRateEstimationFixtures
EpiAwareSkills.GrowthRateEstimationFixtures.generate_growth_rate_fixtures
EpiAwareSkills.RtEstimationFixtures
EpiAwareSkills.RtEstimationFixtures.generate_rt_fixtures
EpiAwareSkills.NowcastingFixtures
EpiAwareSkills.NowcastingFixtures.generate_nowcasting_fixtures
EpiAwareSkills.EpidemicForecastingFixtures
EpiAwareSkills.EpidemicForecastingFixtures.generate_epidemic_forecasting_fixtures
EpiAwareSkills.ForecastEvaluationFixtures
EpiAwareSkills.ForecastEvaluationFixtures.generate_forecast_evaluation_fixtures
EpiAwareSkills.TransmissionPairsFixtures
EpiAwareSkills.TransmissionPairsFixtures.generate_transmission_pairs_fixtures
EpiAwareSkills.SeverityEstimationFixtures
EpiAwareSkills.SeverityEstimationFixtures.generate_severity_estimation_fixtures
```
