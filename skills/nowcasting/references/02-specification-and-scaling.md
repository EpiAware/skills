# Stage 2: Specification and Algorithmic Scaling

Prerequisite: `## Stage 1` in `nowcast-analysis-log.md` with cutoff `T`, max delay `D`, and detected reporting features.
Ask the user which language, tool, and modelling paradigm they want to use before writing model code.
If the user opts into EpiAware Julia tools, load `epiaware-packages` (`composable-recurrences.md`, `scoring-rules.md`, and `examples-counts.md`) or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages).

## Steps

1. **Choose a method-neutral nowcasting formulation**.
   Keep the latent incidence process, reporting-delay process, and observation noise distinct.
   As a closed-form baseline, estimate conditioned right-truncated delay ratios $\hat{\theta}_d = \sum_{t \le T-d} n_{t,d} / \sum_{t \le T-d} n_{t,\le d-1}$ with $n_{t,\le d-1} = \sum_{k=0}^{d-1} n_{t,k}$ ([Lawless 1994](https://doi.org/10.2307/3315826)).
   Combine the resulting completeness $F_s = \sum_{d=0}^{\min(D, T-s)} w_{s,d}$ with a $\operatorname{Gamma}(\alpha, \beta)$ prior on $\lambda_s$.
   Remaining Poisson reports then follow the exact sampler-free predictive distribution $N_s - N_s(T) \mid N_s(T) \sim \operatorname{NegativeBinomial}(\alpha + N_s(T), (\beta + F_s) / (\beta + 1))$.
   Never use unconditioned raw column sums or naive row proportions.
   Generative triangle models pair a smooth or mechanistic $\lambda_t$ with a delay distribution $w_{t,d}$ over $d = 0..D$ ([Höhle & an der Heiden 2014](https://doi.org/10.1111/biom.12194), [Günther et al. 2021](https://doi.org/10.1002/bimj.202000112), [Lison et al. 2024](https://doi.org/10.1371/journal.pcbi.1012021), [Wolffram et al. 2023](https://doi.org/10.1371/journal.pcbi.1011394)).
   Use an overdispersed cell or total count observation model such as Negative Binomial rather than Poisson ([McGough et al. 2020](https://doi.org/10.1371/journal.pcbi.1007735)).
2. **Place calendar and time-varying effects on the right axis**.
   Express report-date effects via discrete-time hazards $h_{s,d} = \operatorname{logit}^{-1}(\beta_d + \eta_{s+d})$ with $m_{s,d} = h_{s,d} \prod_{k < d} (1 - h_{s,k})$ and normalised $w_{s,d} = m_{s,d} / \sum_{j=0}^{D} m_{s,j}$.
   Avoid naive multiplicative scalers on $w_{s,d}$, which break $\sum_{d=0}^{D} w_{s,d} = 1$.
   Model weekend and holiday reporting dips on **report date** $s + d$ along triangle diagonals.
   Model reporting backlogs or speedups via time-varying hazards or reference-date cohort weights so each cohort sums to one across $d = 0..D$.
   Place reference-date weekday effects such as lower weekend testing in the incidence or ascertainment component, not the reporting-delay component.
3. **Enforce observed-to-date conditioning and zero handling**.
   Construct final nowcasts as $N_t = N_t^{\text{obs}} + N_t^{\text{miss}}$, predicting only unobserved cells ($d > T - t$) so predictive quantiles never fall below $N_t^{\text{obs}}$.
   Handle small completeness $\hat{F}_t \to 0$ and zero-count recent rows explicitly through Bayesian shrinkage, generative incidence priors, or a documented zero-count rule.
   Report expected latent incidence $\lambda_t$ separately from completed-count nowcasts $N_t$ if both are needed.
4. **Check algorithmic and statistical scaling**.
   Record how parameter count, memory, and likelihood evaluations scale across reference days `T`, maximum delay `D`, and strata `S`.
   Cap `D` so triangle operations scale as $O(S T D)$ rather than $O(S T^2)$, and cache unique delay PMFs across shared covariate patterns.
   Assess partial pooling and dimensionality when `S` includes sparse strata with zero recent reports.
   Skip raw wall-clock speed tests.
5. **Lock Stage 3 fixtures and generic priors**.
   Include `N1_stationary_overdispersed` as the mandatory baseline.
   Add `N2_report_day_of_week` when modelling report-date calendar effects, and add `N3_time_varying_delay` when modelling time-varying delays.
   For Bayesian models, declare one generic weakly informative prior specification before viewing any fixture references.

Log `## Stage 2` in `nowcast-analysis-log.md` with specification, scaling summary, generic priors, and locked fixtures, then open [03-verify-canonical.md](03-verify-canonical.md).
