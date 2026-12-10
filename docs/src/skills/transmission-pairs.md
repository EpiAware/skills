# [Transmission Pairs](@id skill-transmission-pairs)

The `transmission-pairs` skill guides method- and tool-neutral estimation of serial intervals, generation intervals, and presymptomatic fractions from transmission pairs, contact-tracing clusters, and transmission trees.
It closes the generation-interval supply gap for downstream `rt-estimation` and `growth-rate-estimation` analyses.

## Methodological Grounding

The five-stage workflow operationalises Charniga et al. (2024) Table 3 alongside intrinsic versus realised generation-interval theory, multi-infector mixture likelihoods, and joint incubation-period deconvolution.

- **Stage 1 (Scope and data audit)** separates intrinsic `GI`, forward and backward realised `GI`, and `SI`, auditing interval censoring, negative serial intervals, direction basis, and cluster ambiguity.
- **Stage 2 (Specification and scaling)** specifies signed daily doubly interval-censored models, candidate-infector mixture likelihoods, or joint `SI = GI + IP_2 - IP_1` deconvolution, and checks scaling across pairs and candidate multiplicity.
- **Stage 3 (Canonical verification)** verifies `SHA256SUMS`, deterministic Tier 1 off-truth checks, and blind commit-before-reveal Tier 2 recovery across `P1`–`P3`.
- **Stage 4 (Fitting and criticism)** runs prior predictive checks, observed-scale discrete PPCs (including negative-SI proportions), and mandatory high-confidence-pair sensitivity fits.
- **Stage 5 (Reporting and handoff)** completes the Charniga Table 3 checklist and exports 1-indexed `gi_pmf_lag1` (`g_0 = 0`) and joint parameter draws for `rt-estimation`.

## Key Pitfalls Guarded

- Dropping, clamping, or re-ordering negative serial intervals by symptom onset date when presymptomatic spread is present.
- Assigning ambiguous multi-infector clusters to the nearest or earliest preceding onset instead of marginalising over candidate infectors.
- Substituting serial-interval variance directly for generation-interval variance instead of accounting for `Var(SI) = Var(GI) + 2 Var(IP)`.
- Confusing backward realised generation intervals observed during epidemic growth with the intrinsic generation interval.

## Optional EpiAware Packages

When a user opts into EpiAware Julia tools for implementation or an optional cross-check, Stages 2 and 4 point to the standalone `epiaware-packages` skill (see [Optional Julia, Package, and Contributing Skills](@ref skill-tooling)).
