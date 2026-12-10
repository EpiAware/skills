# Growth Rate Estimation Canonical Fixtures

These static CSV and JSON files provide deterministic, language-neutral verification for time-varying exponential growth rate estimation and discrete Wallinga–Lipsitch conversion with zero Julia or Python runtime dependency for skill users.

## File Layout

- `data/manifest.json`: observable metadata, indexing conventions, discrete generation-interval and delay PMFs, and fixture triggers (zero ground truth).
- `data/G1_overdispersed_changing_growth.csv`: mandatory baseline with smoothly changing $r(t)$ across zero and Negative Binomial overdispersion.
- `data/G2_realtime_truncated_growth.csv`: ongoing positive growth observed at a real-time cutoff with known reporting completeness `completeness_F`.
- `data/G3_wallinga_lipsitch_conversion.csv` and `data/G3_gi_pmf.csv`: growth-rate scenarios (`r_est, r_se`) paired with a lag-1-first discrete generation-interval PMF (`gi_pmf`) and wider-variance serial-interval comparator (`si_pmf`).
- `reference/tier1/tier1_checks.json`: off-truth renewal growth operator, discrete Wallinga–Lipsitch MGF, doubling-time, and NB2 $\Delta\ell$ checks.
- `reference/tier2/*.json`: held-out truth trajectories, calibrated NB2 smoother and renewal-derived benchmarks, and negative-control failure signatures (inspect only after blind commit).
- `SHA256SUMS`: SHA-256 checksums for all fixture files (`shasum -a 256 -c SHA256SUMS`).

## Verification Rules

1. Verify file integrity with `shasum -a 256 -c SHA256SUMS` before running any estimation code.
2. Pass Tier 1 checks from `reference/tier1/tier1_checks.json` first.
3. Run your unmodified growth-rate estimator and Wallinga–Lipsitch converter blindly on all triggered CSVs in `data/` and commit your script and outputs to `growth-rate-analysis-log.md` and git before opening `reference/tier2/`.
4. Verify RMSE and 95% credible-interval coverage on `G1`, positive recent-growth recovery on `G2`, and exact discrete MGF agreement on `G3`.
