# Stage 2: Specification and Algorithmic Scaling

## Entry Gate

Verify that `nowcast-analysis-log.md` contains a completed Stage 1 audit.
Ask the user which language, tool, and modelling paradigm they want to use before writing model code.
If the user chooses EpiAware Julia packages to implement this model, load the `epiaware-packages` skill (or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Steps

1. **Choose a method-neutral nowcasting formulation**.
   Keep the latent incidence process, reporting-delay process, and observation noise distinct.
   As a closed-form baseline, estimate conditioned right-truncated delay ratios $\hat{\theta}_d = \sum_{t \le T-d} n_{t,d} / \sum_{t \le T-d} n_{t,\le d-1}$ with $n_{t,\le d-1} = \sum_{k=0}^{d-1} n_{t,k}$ ([Lawless 1994](https://doi.org/10.2307/3315826)).
   Combine the resulting completeness $F_s = \sum_{d=0}^{\min(D, T-s)} w_{s,d}$ with a $\operatorname{Gamma}(\alpha, \beta)$ prior on $\lambda_s$.
   Remaining Poisson reports then follow the exact sampler-free predictive distribution $N_s - N_s(T) \mid N_s(T) \sim \operatorname{NegativeBinomial}(\alpha + N_s(T), (\beta + F_s) / (\beta + 1))$.
   Never use unconditioned raw column sums or naive row proportions.
   Generative triangle models pair a smooth or mechanistic $\lambda_t$ with a delay distribution $w_{t,d}$ over $d = 0..D$ ([Höhle & an der Heiden 2014](https://doi.org/10.1111/biom.12194), [Günther et al. 2021](https://doi.org/10.1002/bimj.202000112), [Lison et al. 2024](https://doi.org/10.1371/journal.pcbi.1012021), [Wolffram et al. 2023](https://doi.org/10.1371/journal.pcbi.1011394)).
   Use an overdispersed cell or total count observation model, typically Negative Binomial rather than Poisson ([McGough et al. 2020](https://doi.org/10.1371/journal.pcbi.1007735)).
2. **Place calendar and time-varying effects on the right axis**.
   Express report-date effects via discrete-time hazards $h_{s,d} = \operatorname{logit}^{-1}(\beta_d + \eta_{s+d})$ with $m_{s,d} = h_{s,d} \prod_{k < d} (1 - h_{s,k})$ and normalised $w_{s,d} = m_{s,d} / \sum_{j=0}^{D} m_{s,j}$.
   Avoid naive multiplicative scalers on $w_{s,d}$, which break $\sum_{d=0}^{D} w_{s,d} = 1$.
   Model weekend and holiday reporting dips on **report date** $s + d$ (diagonals of the triangle).
   Model reporting backlogs or speedups via time-varying hazards or reference-date cohort weights so each cohort sums to one across $d = 0..D$.
   Place reference-date weekday effects (such as fewer tests taken at weekends) in the incidence or ascertainment component, not the reporting-delay component.
3. **Enforce observed-to-date conditioning and zero handling**.
   Construct final nowcasts as $N_t = N_t^{\text{obs}} + N_t^{\text{miss}}$, predicting only unobserved cells ($d > T - t$) so predictive quantiles never fall below $N_t^{\text{obs}}$.
   Handle small completeness $\hat{F}_t \to 0$ and zero-count recent rows explicitly (via Bayesian shrinkage, generative incidence priors, or an explicit zero-count adjustment).
   Report expected latent incidence $\lambda_t$ separately from completed-count nowcasts $N_t$ if both are needed.
4. **Check algorithmic and statistical scaling (no raw wall-clock tests)**.
   Record how parameter count, memory, and likelihood evaluations scale across reference days `T`, maximum delay `D`, and strata `S`.
   Confirm triangle operations scale as $O(S T D)$ by capping `D` rather than $O(S T^2)$.
   Cache unique delay PMFs across shared covariate patterns (such as weekday or stratum) rather than recomputing $S \times T$ identical PMFs.
   Assess partial pooling and dimensionality when `S` includes sparse strata with zero recent reports.
5. **Lock Stage 3 fixture applicability and generic priors**.
   Select applicable canonical fixtures deterministically from the Stage 1 audit.
   Include `N1_stationary_overdispersed` as the mandatory baseline for all models.
   Add `N2_report_day_of_week` when modelling report-date calendar effects, and add `N3_time_varying_delay` when modelling time-varying delays.
   If fitting a Bayesian model, declare one generic weakly informative prior specification before viewing any fixture references.

## Exit Gate

Append the Stage 2 specification, scaling summary, generic priors, and locked fixture list to `nowcast-analysis-log.md`.
Proceed to [03-verify-canonical.md](03-verify-canonical.md).
