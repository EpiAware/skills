# [Nowcasting](@id skill-nowcasting)

The `nowcasting` skill guides real-time correction of right-truncated reporting triangles across empirical chain-ladder, non-parametric GAM, and generative hazard models.
It keeps estimand definitions, delay conditioning, and uncertainty calibration consistent across methods.

## Methodological Grounding

The workflow separates reference-date incidence dynamics from reporting-delay processes and enforces honest evaluation of incomplete data.

- **Stage 1 (Scope and data audit)** audits triangle dimensions `(reference_date, report_date, delay, count)`, maximum delay `D`, completed-within-`D` estimands, and calendar or drift structure.
- **Stage 2 (Specification and scaling)** selects empirical or generative formulations, checks triangle scaling `O(S T D)`, and declares applicable fixtures.
- **Stage 3 (Canonical verification)** checks completeness CDFs, toy chain-ladder arithmetic, and cell-wise likelihoods (Tier 1) plus blind nowcast recovery across fixtures `N1`–`N3` (Tier 2).
- **Stage 4 (Fitting and criticism)** audits residual structure by delay and weekday, checks interval coverage on matured cutoffs, and hands retrospective scoring to `forecast-evaluation`.
- **Stage 5 (Reporting and handoff)** completes the nowcasting checklist, exports full quantile grids including `0.01` and `0.99`, and passes completeness or count draws cleanly to `rt-estimation`.

## Key Pitfalls Guarded

- Estimating empirical delay PMFs from raw column sums without conditioning on available reporting horizon `T - t`.
- Assuming Poisson variance on overdispersed reporting counts, causing severe 90% interval under-coverage.
- Mistaking report-date weekend dips for real incidence drops, or confusing reference-date weekday testing effects with reporting delays.
- Applying stationary delay assumptions when recent triangle rows show reporting slowdown or speedup.
- Feeding nowcast medians into `rt-estimation` instead of passing completeness, joint models, or posterior draws.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for implementation or an optional cross-check, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
