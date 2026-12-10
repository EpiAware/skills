# Canonical Delay-Distribution Fixtures

These static UTF-8 CSV and JSON files verify the core delay mechanism of any model in any language without requiring Julia or Python at validation time.
Where your real model is joint (for example, simultaneous $R_t$ and delay estimation), isolate and test the exact delay module imported by that model against these fixtures before integration.

## Integrity Verification

Before running Stage 03 tests, verify that no fixture or reference file has been altered:

```bash
shasum -a 256 -c SHA256SUMS
```

For CI pipelines, prefer pinning fixtures from an immutable git tag (`raw.githubusercontent.com/EpiAware/skills/vX.Y.Z/skills/delay-distribution/assets/fixtures/...`).

## Unified CSV Schema (`data/*.csv`)

Every fixture shares seven plain columns:

| Column | Meaning |
| :--- | :--- |
| `id` | Integer record identifier (`1..N`). |
| `p_lower`, `p_upper` | Primary event interval $[P_L, P_U]$ in days. |
| `s_lower`, `s_upper` | Secondary event interval $[S_L, S_U]$ in days (blank when `is_right_censored = 1`). |
| `is_right_censored` | `1` when the secondary event had not occurred by `obs_cutoff`, else `0`. |
| `obs_cutoff` | Observation cutoff time $T$ in days (blank when neither truncated nor right-censored). |

### Critical Schema Conventions

1. **Ascertainment direction** is stated in `data/manifest.json` (`ascertainment: "complete" | "primary" | "secondary"`).
   When `ascertainment` is `"primary"`, `obs_cutoff` marks right censoring (cases with $t_2 > T$ remain in the CSV with `is_right_censored = 1`).
   When `ascertainment` is `"secondary"`, `obs_cutoff` marks right truncation (cases with $t_2 > T$ were never ascertained).
2. **Raw unclipped `s_upper`**: CSV files always store the raw reporting bin upper bound `s_upper = s_lower + w_S`.
   On right-truncated fixtures with partial final bins (`C4`), `s_upper` exceeds `obs_cutoff` for records in the final bin, and your likelihood must clip the upper integration bound to `min(s_upper, obs_cutoff)`.
3. **Exact continuous time**: Users building continuous-time survival or truncation models without interval censoring should treat window widths $w_P, w_S \to 0$.

## Fixture Scenarios (`data/manifest.json`)

| ID | Group | Regime Trigger | Observable Design |
| :--- | :--- | :--- | :--- |
| `C1_dic_daily_short` | Core | Mandatory baseline for all models | Daily $w_P=1, w_S=1$, short skewed positive delay, $N=800$. |
| `C2_dic_mixed_windows` | Core | Unequal, variable, or overlapping windows | Mixed $w_P \in \{0.5..7\}$, $w_S \in \{0.5..7\}$, arbitrary phases and overlaps, $N=1400$. |
| `C3_rcens_dic` | Core | Primary-ascertained right-censored cohort | Daily windows, $P_L \in 0..11$, cutoff $T=12$, right-censored records present, $N=2400$. |
| `C4_outbreak_trunc_partial` | Core | Right-truncated or growing-outbreak analysis | Secondary-ascertained at $T=16$, growth $r=0.22$/day, $w_P=1$, calendar 3-day $w_S=3$ with partial final bin `[15, 18)`, $N=800$. |
| `F1e_dic_tilted_primary` | Optional | Wide primary windows under rapid growth | Weekly primary $w_P=7$ with exponential tilt $r=0.25$/day, daily $w_S=1$, $N=600$. |
| `F5_serial_interval_signed` | Optional | Serial intervals allowing negative values | Daily $w_P=1, w_S=1$ with negative observed delays $S_L < P_L$, $N=800$. |

## Directory Separation

- `data/`: Observable inputs and regime metadata only (zero ground truth).
- `reference/tier1/` holds exact likelihood and PMF/CDF checks at three strictly off-truth parameter points (`theta_a`, `theta_b`, `theta_c`).
  It contains zero ground truth and may be inspected during Tier 1 verification.
- `reference/tier2/` holds reference dataset MLEs with asymptotic SEs across families, true DGP summaries, and negative controls.
  Inspect this directory only after committing blind Tier 2 fits.

## Bayesian NUTS Calibration

Maintainers can reproduce Bayesian tolerance checks across all six fixtures using `dev/calibration/delay_distribution.jl` with its isolated `dev/calibration/Project.toml` environment (`Wren.jl` NUTS).
Across `C1`–`C4`, `F1e`, and `F5`, generic weakly informative priors track the reference MLE within `0.10` SE and match Wald 95% interval widths closely.
