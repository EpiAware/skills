# [Severity Estimation](@id skill-severity-estimation)

The `severity-estimation` skill guides real-time estimation of Case, Hospitalisation, and Infection Fatality Ratios (CFR, HFR, and IFR) across aggregate surveillance counts, competing-risks linelists, and age- or risk-stratified data.
It keeps estimands, delay adjustment, competing outcomes, and ascertainment caveats consistent across languages and inference methods.

## Methodological Grounding

The workflow draws on Garske et al. (2009), Nishiura et al. (2009), Ghani et al. (2005), Jewell et al. (2007), Reich et al. (2012), Verity et al. (2020), and Overton et al. (2022).

- **Stage 1 (Scope and audit)** defines CFR, HFR, or IFR along the ascertainment pyramid, audits censoring and competing outcomes, and checks sparsity and temporal shifts.
- **Stage 2 (Specification and scaling)** selects aggregate delay convolution (`u_t`), non-parametric or mixture-cure competing-risks models, hierarchical partial pooling, and scaling checks across `(N, T, D, G)`.
- **Stage 3 (Canonical verification)** checks deterministic convolution and competing-risks `delta_ll` (Tier 1) plus blind recovery across fixtures `S1`–`S3` (Tier 2).
- **Stage 4 (Fitting and criticism)** runs prior-predictive checks, convergence audits, observed-scale visual PPCs, and delay and ascertainment sensitivity analyses.
- **Stage 5 (Reporting and handoff)** completes the severity checklist, reports crude and adjusted ratios together, states relative versus absolute caveats, and exports `severity_summary.csv` and `severity_draws.csv`.

## Key Pitfalls Guarded

- Dividing cumulative deaths by cumulative cases (`D(T)/C(T)`) during epidemic growth, severely underestimating CFR.
- Restricting linelists to resolved cases (`D/(D+R)`), biasing CFR upward when onset-to-death is shorter than onset-to-recovery.
- Dropping right-censored patients or failing to propagate onset-to-death delay uncertainty from `delay-distribution`.
- Pooling across age or risk strata when severity spans an order of magnitude, or conflating reported CFR with true IFR.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for implementation or an optional cross-check, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
