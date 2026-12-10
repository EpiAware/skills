# [Walkthrough: Nowcasting to Forecast Evaluation](@id tutorial-nowcast-to-evaluation)

This worked walkthrough illustrates how an analyst in any language runs `nowcasting` on an incomplete reporting triangle and hands off retrospective multi-vintage draws to `forecast-evaluation`.
No Julia or Python runtime is required for skill users.

## Part 1: Real-Time Nowcasting (`nowcast-analysis-log.md`)

### Stage 1: Triangle Audit

The analyst inspects a hospital reporting triangle frozen on a Sunday cutoff with schema `(reference_date, report_date, delay, count)`, 0-indexed delays `d = 0..14` (`15` delay classes), and visible weekend reporting dips.
They record the completed-within-`D` estimand, Sunday cutoff, and report-date calendar structure in `nowcast-analysis-log.md`.

### Stage 2: Specification, Scaling, and Locked Fixtures

The analyst pairs a smooth latent incidence process with discrete report-date weekday delay effects (along diagonals $s = t + d$) and Negative Binomial observation noise.
They confirm $O(S T D)$ triangle scaling with cached delay PMFs, enforce observed-to-date conditioning ($N_t = N_t^{\text{obs}} + N_t^{\text{miss}}$), and lock canonical fixtures `N1_stationary_overdispersed` and `N2_report_day_of_week`.

### Stage 3: Commit-Before-Reveal Verification

The analyst verifies `shasum -a 256 -c SHA256SUMS`, passes Tier 1 completeness and off-truth likelihood checks, and runs their unmodified nowcast code blindly on `N1` and `N2`.
They log blind quantile outputs and commit script and `nowcast-analysis-log.md` before opening `assets/fixtures/reference/tier2/` to verify monotonicity, WIS, coverage, and completeness error.

### Stage 4–5: Real-Data Triangle PPCs and Vintage Export

On real data, posterior-predictive triangle checks across lag `d`, report weekday, and recent reference dates confirm that weekend residuals disappear and `q_0.05 >= observed_to_date` holds everywhere.
They export `outputs/nowcast_draws.csv` (`origin_date, reference_date, horizon, draw_id, value`) across 12 weekly retrospective origins alongside a single model-independent matured truth vintage table.

## Part 2: Probabilistic Evaluation (`evaluation-analysis-log.md`)

1. **Stage 1–2 (Audit and Visual Criticism)**: Log the 12-origin evaluation archive and truth vintage in `evaluation-analysis-log.md`, then inspect trajectories on both `natural` and `log1p` scales before computing summary tables.
2. **Stage 3 (Canonical Scoring Verification)**: Verify `SHA256SUMS`, pass Tier 1 `E0_unit_kernel` exact score identities, and commit blind scoring runs on `E1`–`E3` before opening `assets/fixtures/reference/tier2/`.
3. **Stage 4 (Dual-Scale, Joint, and Relative Scoring)**: Report marginal `crps` or `wis` alongside joint `es` and `vs` on both `natural` and `log1p` scales (transforming predictions and observations before scoring, never taking `log(CRPS)`).
   Compute collective relative scores by averaging first over strictly matched targets and then dividing by the baseline mean score (Pohle et al. 2026), paired with discrete bias and Czado non-randomised PIT histograms.
4. **Stage 5 (Honest Checklist Sign-Off)**: Complete the evaluation checklist honestly (`🟢` for verified dual-scale, joint, vintage-aligned metrics; `🟡` for remaining caveats such as holiday-week sparsity) and record deployment recommendations.
