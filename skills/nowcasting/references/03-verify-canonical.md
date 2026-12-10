# Stage 3: Canonical Verification

## Entry Gate

Verify that `nowcast-analysis-log.md` records Stage 1 and Stage 2, including the locked fixture list and generic priors.
Do not read `assets/fixtures/reference/tier2/` until Step 3 is committed.

## Steps

1. **Verify fixture integrity and module identity**.
   Run `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` and confirm every file passes.
   Test the exact imported module or model file that will run on the real dataset, never a throwaway copy.
   Record its file path and git SHA in `nowcast-analysis-log.md`.
   Read all CSV inputs, off-truth points, and thresholds by file path with zero inline numeric literals.
2. **Run Tier 1 off-truth deterministic checks (`assets/fixtures/reference/tier1/tier1_checks.json`)**.
   Zero fixture truth appears in `tier1/`.
   - **Tier 1a (universal)**: check reported completeness $F_s = \sum_{d=0}^{\min(D, T-s)} w_{s,d}$ (`atol <= 1e-6`) on the off-truth stationary PMF, report-date weekend logit-hazard, and primary-indexed time-varying delay.
     Check `stationary_conjugate_off_truth` for the exact closed-form Gamma–Poisson posterior predictive quantiles (`atol <= 1e-12`).
     Empirical delay-ratio implementations also verify the 5x4 deterministic conditioned toy triangle (`atol <= 1e-6`).
   - **Tier 1b (likelihood-exposing generative models)**: verify observed-triangle log-likelihood differences $\Delta\ell_{ab}$ and $\Delta\ell_{ac}$ (`rtol <= 1e-4`) across the three off-truth parameter tuples on `N1_stationary_overdispersed.csv` over all observed cells $t + d \le T$ including zeros.
     Cell-wise independent NB2 models check both Poisson and NB2 $\Delta\ell$.
     Total-NB times multinomial or Dirichlet-multinomial models check Poisson $\Delta\ell$ (identical under both formulations) and skip cell-wise NB2 $\Delta\ell$.
     Optionally, if your model or custom likelihood exposes gradients, confirm `grad_loglik` (or `poisson_grad_loglik`, ordered by `grad_param_names` or `poisson_grad_param_names`) matches within `rtol <= 1e-4`.
     Purely empirical methods skip Tier 1b cleanly.
3. **Blind Tier 2 fit and commit-before-reveal**.
   Run the unmodified user nowcast implementation on every triggered CSV in `assets/fixtures/data/` (`N1`, plus `N2` and `N3` if triggered).
   Record the standalone test script, priors, and raw outputs (per-day predictive quantiles or draws and explicit completeness $F_s$ if exposed) in `nowcast-analysis-log.md` and create a real `git commit` before opening `assets/fixtures/reference/tier2/`.
4. **Reveal Tier 2 and check criteria**.
   Verify all hard checks from `reference/tier2/<id>.json` over the active evaluation window:
   - Monotonicity: `min(q05 - observed_to_date) >= 0`.
   - Accuracy and collective relative skill: check `mean_wis <= max_mean_wis` and compare against pre-computed `stationary_conjugate_baseline` scores (`wis`, `crps`, `es`, `vs` on natural and `log1p` scales).
     Compute collective relative scores $\bar{S}_{\text{user}} / \bar{S}_{\text{baseline}}$ (average first, then normalise per [Pohle et al. 2026](https://arxiv.org/abs/2612.07524)) and verify `max_rel_mean_wis`, `max_rel_mean_crps`, and `max_rel_energy_score`.
     Complex models must strictly beat the stationary conjugate baseline (`< 1`) under overdispersion (`N1`), report-day hazards (`N2`), and time-varying delays (`N3`).
   - Calibration and width cap: integer covered days `>= min_covered_days` (`5/8` on `N1`/`N3`, `4/7` on `N2`) and `mean_width_90` inside `[interval_90_width_min, interval_90_width_max]`.
   - Bias and implied completeness: `abs(rel_bias) <= max_abs_rel_bias` and `abs(mean(observed_to_date / median - completeness_active)) <= max_abs_mean_implied_completeness_err`, plus `max_abs_completeness_err <= max_abs_completeness_err` if explicit $F_s$ is exposed.
   If a check fails, match the error signature against `negative_controls` in the JSON, fix the implementation (never edit fixtures or widen thresholds), and rerun from Step 3.
5. **Prior-dominance and fresh-seed self-simulation**.
   Bayesian models refit `N1` with the baseline log-incidence or log-delay prior location shifted by `+0.5` and confirm active-window posterior medians shift by `< 0.25` posterior SD with posterior SD / prior-predictive SD `< 0.2`.
   All users simulate one fresh-seed reporting triangle from their own model in their own language and verify parameter and count recovery before real data.

## Exit Gate

Append Tier 1 results, commit SHA, Tier 2 pass summary, prior-dominance check, and fresh-seed self-simulation summary to `nowcast-analysis-log.md`.
Proceed to [04-fit-and-diagnose.md](04-fit-and-diagnose.md).
