# Stage 2: Model Specification, Scaling, and Fixture Triggers

Requires `## Stage 1` logged in `severity-analysis-log.md`. Specify the severity and delay model in the user's chosen language and inference paradigm without hardcoding any tool.

## Steps
1. **Choose the aggregate or linelist formulation**.
    - **Aggregate series**: convolve observed cases with a 0-indexed onset-to-death PMF `f_d` to obtain expected resolved cases `u_t = sum_{d=0}^{min(t-1, D)} f_d C_{t-d}` per [Nishiura et al. (2009)](https://doi.org/10.1371/journal.pone.0006852), modelling deaths via Poisson, Binomial, or overdispersed Beta-Binomial or Negative Binomial likelihoods.

    - **Linelist with competing outcomes**: choose either non-parametric competing-risks cumulative incidence (Aalen–Johansen or Kaplan–Meier, noting early-outbreak tail identifiability limits in [Jewell et al. (2007)](https://doi.org/10.1002/sim.2700)) or parametric mixture-cure survival modelling per [Ghani et al. (2005)](https://doi.org/10.1093/aje/kwi230).

    - Consult applied open-source line-list examples in [cfrnow](https://github.com/epiforecasts/cfrnow) (Bayesian mixture-cure with covariates on both fatality probability and delay) and [bdbv-linelist-analysis](https://github.com/epiforecasts/bdbv-linelist-analysis) (joint delay and stratified CFR modelling).

2. **Choose staged handoff versus joint estimation**. For aggregate data, consume `delay-distribution` Stage 5 posterior draws (`delay-posterior-draws.csv`) and propagate delay uncertainty across draws rather than conditioning on a single fixed point PMF. For primary-ascertained linelists with outcome dates, estimate CFR jointly with onset-to-death and onset-to-recovery delays so right censoring and competing risks share one coherent likelihood.

3. **Specify stratification and temporal variation**. For age or risk strata with sparse counts, use hierarchical partial pooling across strata and report relative CFR ratios (invariant to constant under-reporting per [Reich et al. (2012)](https://doi.org/10.1111/j.1541-0420.2011.01709.x)) alongside demography-adjusted absolute estimates per [Verity et al. (2020)](https://doi.org/10.1016/S1473-3099(20)30243-7). When severity shifts across variants or interventions, distinguish cohort-based instantaneous CFR from cumulative overall CFR following [Overton et al. (2022)](https://doi.org/10.1371/journal.pcbi.1010554).

4. **Audit algorithmic and statistical scaling**. Check complexity across cases `N`, time steps `T`, maximum delay `D`, strata `G`, and posterior draws `S` (`O(S T D G)` for aggregate convolution; `O(S N)` for linelist likelihoods) and avoid hierarchical funnel geometry on sparse strata using non-centred parameterisations.

5. **Lock Stage 3 fixture triggers**. Read [assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/severity-estimation/assets/fixtures/README.md) (zero ground truth) and record which of `S1` (mandatory aggregate baseline), `S2` (competing-risks linelist), and `S3` (age-stratified sparse) apply. If the user opts into EpiAware Julia packages for implementation or an optional cross-check, consult `epiaware-packages` (specifically the `ComposableRecurrences.jl` and `CensoredDistributions.jl` reference cards).

Log `## Stage 2` in `severity-analysis-log.md`: model equations, delay propagation plan, priors, scaling check, and locked Stage 3 fixture triggers.
