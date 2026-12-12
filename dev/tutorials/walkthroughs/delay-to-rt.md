# Walkthrough: Delay Estimation to Rt Handoff

This worked walkthrough illustrates how an analyst using any statistical language (such as R, Stan, Python, or Julia) runs `delay-distribution` and hands off uncertainty-preserving delay PMFs into `rt-estimation`. No Julia or Python runtime is required for skill users.

## Part 1: Delay Distribution (`delay-analysis-log.md`)

### Stage 1: Scope and Data Audit

The analyst receives a hospital-admission linelist collected up to day 28 of a growing outbreak (`cutoff_day = 28.0`) with daily calendar onset and admission dates. They create `delay-analysis-log.md` and record the target estimand (forward symptom-onset-to-admission delay), secondary-event ascertainment, daily interval widths (`w_P = w_S = 1`), and active right truncation at cutoff (Charniga Fig 3).

### Stage 2: Specification, Scaling, and Locked Fixtures

The analyst selects LogNormal and Gamma candidate families with explicit natural-scale conversions and locks the observation order (`primary -> truncate -> secondary bin`), clipping partial final bins at `min(s_upper, obs_cutoff)`. They verify $O(U)$ scaling by aggregating unique `(p_l, p_u, s_l, s_u, is_rc, cutoff)` cells and lock canonical fixtures `C1_dic_daily_short` and `C4_outbreak_trunc_partial` before touching any reference files.

### Stage 3: Commit-Before-Reveal Verification

The analyst verifies `shasum -a 256 -c SHA256SUMS`, passes Tier 1 off-truth $\Delta\ell$ checks, and fits their unmodified delay module blindly to `C1` and `C4`. They log the blind estimates in `delay-analysis-log.md` and commit both script and log (`git commit`) before opening `assets/fixtures/reference/tier2/` to verify parameter recovery and negative controls.

### Stage 4: Real-Data Fit and Visual PPCs

After checking prior-predictive plausibility and MCMC convergence ($\hat{R} < 1.01$, zero divergences, tail ESS $> 1000$), the analyst passes posterior draws through the full observation simulator (primary window, delay, truncation, secondary binning). Observed-scale visual PPC overlays confirm that the LogNormal family reproduces empirical daily bars and ECDFs better than Gamma, and a shifted-prior rerun confirms data dominance.

### Stage 5: Honest Checklist and Handoff

The analyst records the Charniga checklist with exact file pointers:

| Item                                                    | Status | Location                        | Note                         |
|:------------------------------------------------------- |:------ |:------------------------------- |:---------------------------- |
| Forward delay estimand and ascertainment logged         | ✅      | `delay-analysis-log.md#stage-1` | Secondary-ascertained cohort |
| Double interval censoring and right truncation modelled | ✅      | `scripts/fit_delay.R`           | Passed `C1` and `C4` blind   |
| External prior-sensitivity check for time-varying delay | 🟡      | `delay-analysis-log.md#stage-4` | Stationary delay assumed     |

They export `outputs/delay-handoff.json` and `outputs/delay-posterior-draws.csv` containing a **0-indexed** observation delay PMF (`d = 0..D`) alongside posterior draws rather than a single point median.

## Part 2: Time-Varying $R_t$ (`rt-analysis-log.md`)
1. **Stage 1**: Log the handoff contract in `rt-analysis-log.md`, keeping the imported observation delay lag-0-first (`w[0..L_w-1]`) and the generation interval strictly lag-1-first (`g_0 = 0`, `g[1..L]`).

2. **Stage 2**: Specify a generative forward-convolution renewal model with Negative Binomial observation noise and lock fixtures `R1` and `R3` (plus `R2` when right-truncated).

3. **Stage 3**: Commit blind fixture outputs before revealing `assets/fixtures/reference/tier2/`.

4. **Stage 4–5**: Fit the real incidence series propagating imported delay uncertainty (never plugging in a fixed median delay or shifting counts by the mean delay), inspect observed-scale PPCs, and complete the 12-item $R_t$ checklist honestly.
