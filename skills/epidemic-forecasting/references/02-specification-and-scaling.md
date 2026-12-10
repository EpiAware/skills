---
stage: 2
requires:
  - forecast-analysis-log.md#stage-1
produces: forecast-analysis-log.md#stage-2
next: references/03-verify-canonical.md
---

# Stage 2: Model Specification, Scaling, and Fixture Selection

Separate historical state estimation from forward projection dynamics before fitting data.
Read [../assets/fixtures/README.md](../assets/fixtures/README.md) to lock the Stage 3 fixture set.
If the user chooses EpiAware Julia packages to implement this model, load the `epiaware-packages` skill (or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Steps

1. **Separate historical estimation from forward projection assumptions**.
   In semi-mechanistic renewal models, link latent infections, observation delay convolutions, and right-truncation completeness over the historical window, then specify an explicit forward law for `R_t` or growth rate `r_t` beyond `origin_date` (Abbott et al. 2020, `https://doi.org/10.12688/wellcomeopenres.16006.2`).
   State whether forward dynamics use a damped or mean-reverting process (such as AR(1)), a random walk, susceptible depletion, or declared intervention scenarios.
   Never extrapolate constant exponential growth without horizon-dependent uncertainty widening.
2. **Choose model family and ensemble strategy transparently**.
   Stay neutral across renewal models, semi-mechanistic state-space models, statistical time-series models, and multi-model ensembles (Meakin et al. 2022, `https://doi.org/10.1186/s12916-022-02271-x`).
   Note that case-forecast skill degrades sharply past 1 to 2 weeks during regime shifts and that median ensembles resist single-model tail blow-ups better than linear pools (Cramer et al. 2022, `https://doi.org/10.1073/pnas.2113561119`; Sherratt et al. 2023, `https://doi.org/10.7554/eLife.81916`).
3. **Specify observation noise and joint trajectory sampling**.
   Model count overdispersion explicitly (such as Negative Binomial NB2) rather than Poisson unless dispersion is verified near zero.
   Simulate full joint trajectories across horizons `h = 1..H` and strata `S` within each posterior draw `draw_id` so cross-horizon and cross-location correlations remain intact.
   If counts are right-truncated near `origin_date`, use a joint model, completeness inside the likelihood, or propagation across full `nowcasting` posterior draws (never a point median plug-in).
4. **Check algorithmic and statistical scaling (`O`, `H`, `S`, `m`)**.
   Audit how inference and trajectory simulation scale with retrospective origins `O`, forecast horizons `H`, strata `S`, and posterior draws `m`.
   Prefer hierarchical partial pooling over independent fits on sparse strata and cap simulation draw storage cleanly without dropping joint draw coupling.
   Do not run raw wall-clock speed, GPU, or autodiff micro-benchmarks.
5. **Lock the Stage 3 canonical fixture list**.
   - Mandatory baseline: `F1_turning_point_widening`.
   - Real-time right-truncated series: `F2_realtime_truncated_forecast`.
   - Count-data models: `F3_overdispersed_horizons`.
   Document a justification for any omitted fixture and declare generic weakly informative priors.

## Exit Gate

Append `## Stage 2` to `forecast-analysis-log.md` with historical and forward equations, observation family, scaling checks, module path, generic priors, and locked fixtures.
Proceed to [03-verify-canonical.md](03-verify-canonical.md).
