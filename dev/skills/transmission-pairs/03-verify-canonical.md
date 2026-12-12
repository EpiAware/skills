# Stage 3: Canonical Verification (Commit Before Reveal)

Requires `## Stage 2` logged in `transmission-pairs-analysis-log.md`. Verify the isolated transmission-pair likelihood and estimator against static canonical fixtures before fitting user data, loading [../assets/fixtures/README.md](https://github.com/EpiAware/skills/blob/main/skills/transmission-pairs/assets/fixtures/README.md) before reading any fixture CSV.

## 1. Verify Fixture Integrity

Run `shasum -a 256 -c SHA256SUMS` inside `assets/fixtures/` and confirm every entry passes and matches the digest pinned in `SKILL.md`. Stop immediately if any checksum fails.

## 2. Tier 1 Deterministic Checks

Open `assets/fixtures/reference/tier1/tier1_checks.json` and evaluate the isolated log-likelihood at `off_truth_a` and `off_truth_b` for every triggered fixture.
- Confirm absolute log-likelihood agreement within `abs_tol` (`1e-6`) and exact `delta_ll` agreement.

- Confirm that signed daily double interval censoring on `P1` does not match naive midpoint log-likelihoods.

- Confirm that `P2` mixture likelihood sums over all candidate infectors with `prior_weight` before taking `log`.

- Confirm that `P3` joint log-likelihood sums incubation and deconvolved serial-interval components cleanly.

## 3. Blind Tier 2 Recovery (Commit Before Reveal)

Fit the isolated model to each triggered fixture CSV under `assets/fixtures/data/` without opening `assets/fixtures/reference/tier2/`. Record blind point estimates, standard errors or 95% credible intervals, presymptomatic fraction (`P1`), high-confidence sensitivity (`P2`), and 1-indexed `gi_pmf_lag1` (`P3`) in `transmission-pairs-analysis-log.md`. Commit `transmission-pairs-analysis-log.md` and the tested module to git before opening any file under `assets/fixtures/reference/tier2/`.

## 4. Post-Reveal Scoring and Negative Controls

Compare committed blind estimates against `tier2_bands` in `reference/tier2/<fixture>.json`.
- Verify the model recovers mean, SD, and presymptomatic fraction inside Tier 2 bands while negative controls (`drop_negative_pairs`, `reverse_negative_pairs`, `naive_nearest_onset`, `naive_earliest_onset`, `naive_si_substitution`) fall outside.

- For Bayesian fits, run a prior data-dominance check comparing two generic weakly informative priors and confirm posterior medians shift by less than `0.25` posterior SD.

- Fix any bug in the isolated module and re-run verification before moving to Stage 4.

Log `## Stage 3` in `transmission-pairs-analysis-log.md`: checksum pass, Tier 1 agreement, blind Tier 2 estimates committed before reveal, post-reveal comparison, negative-control checks, and passing commit SHA.
