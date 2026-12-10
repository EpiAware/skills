# Cross-Language Fixture Verification Suite

This directory verifies all 17 committed static fixtures across independent R, Stan, and Julia implementations.
It lives under `dev/cross_language/` outside `skills/` and outside default `Pkg.test()` R and Stan dependencies so skill users and core CI stay fast and zero-Python.

## Scope and Coverage

Every script reads only observable CSV files and `data/manifest.json` under `skills/*/assets/fixtures/data/` before checking results against `reference/tier1/` and `reference/tier2/`.
Valid implementations must pass every applicable Tier 1 and Tier 2 check, while deliberate buggy negative controls must be rejected.

| Language | Scripts | Coverage |
| :--- | :--- | :--- |
| Julia | [julia/verify_julia_fixtures.jl](julia/verify_julia_fixtures.jl) | Standalone user checks across all 17 fixtures (`C1`–`C4`, `F1e`, `F5`, `R1`–`R4`, `N1`–`N3`, `E0`–`E3`) plus negative controls using `CensoredDistributions`, `ComposableRecurrences`, `ScoringRules`, `Distributions`, and `Optim` without importing internal `EpiAwareSkills` fixture generators |
| R | [r/verify_delay_distribution.R](r/verify_delay_distribution.R), [r/verify_rt_estimation.R](r/verify_rt_estimation.R), [r/verify_nowcasting.R](r/verify_nowcasting.R), [r/verify_forecast_evaluation.R](r/verify_forecast_evaluation.R) | All 17 fixtures plus negative controls using base R `stats::optim`, `splines`, `primarycensored`, `baselinenowcast`, and `scoringRules` |
| Stan | [stan/delay_latent.stan](stan/delay_latent.stan), [stan/rt_renewal.stan](stan/rt_renewal.stan), [stan/verify_stan_fixtures.R](stan/verify_stan_fixtures.R) | Latent-variable MCMC on `C1`, `C2`, and `C4` plus generative renewal HMC and unnormalised `neg_binomial_2_lupmf` Tier 1 checks on `R1` and `R2` via `cmdstanr` |

Users evaluating alternative Julia Bayesian packages such as [Wren.jl](https://github.com/JuliaBayes/Wren.jl) can follow the same standalone pattern against `assets/fixtures/data/*.csv`.

## Running Locally

Use [run_matrix.jl](run_matrix.jl) to execute any subset of languages and print a Markdown pass/fail matrix.

```bash
# Run the standalone Julia suite only (fast, no R or Stan needed)
julia --project=. dev/cross_language/run_matrix.jl --only=julia

# Run Julia and R suites together (requires Rscript with jsonlite and scoringRules)
julia --project=. dev/cross_language/run_matrix.jl --only=julia,r

# Run the Stan suite (requires Rscript with cmdstanr and a compiled CmdStan installation)
julia --project=. dev/cross_language/run_matrix.jl --only=stan

# Run all three languages together
julia --project=. dev/cross_language/run_matrix.jl
```

Individual R scripts also run directly via `Rscript`.

```bash
Rscript dev/cross_language/r/verify_delay_distribution.R .
Rscript dev/cross_language/r/verify_rt_estimation.R .
Rscript dev/cross_language/r/verify_nowcasting.R .
Rscript dev/cross_language/r/verify_forecast_evaluation.R .
```

## Scheduled CI Workflow

A scheduled weekly and `workflow_dispatch` GitHub Actions job in [cross-language-fixtures.yml](../../.github/workflows/cross-language-fixtures.yml) runs the Julia and R suites and publishes the pass/fail matrix to the workflow summary.
Running on a weekly schedule keeps routine pull-request CI fast and independent of external R or Stan installations.
