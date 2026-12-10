# Scoring Guide and Common Pitfalls

All scoring rules below follow the lower-is-better (negative orientation) convention.

## Univariate Proper Scores

- **CRPS (ensemble of $m$ draws $x_1, \dots, x_m$ at observation $y$).**
  - EDF estimator (`1/m^2` spread divisor, matching `ScoringRules.crps`):
    $\widehat{\text{CRPS}}_{\text{EDF}} = \frac{1}{m}\sum_i |x_i - y| - \frac{1}{2m^2}\sum_{i,j} |x_i - x_j|$.
  - Fair estimator (`1/(m(m - 1))` spread divisor):
    $\widehat{\text{CRPS}}_{\text{fair}} = \frac{1}{m}\sum_i |x_i - y| - \frac{1}{2m(m-1)}\sum_{i \neq j} |x_i - x_j|$.
  - Use the fair estimator whenever compared models have different draw counts $m$.
- **Weighted Interval Score (WIS, Bracher et al. 2021).**
  For median $q_{0.5}$ and $K$ central intervals $[l_k, u_k]$ at nominal coverage $1 - \alpha_k$ (equivalently $2K + 1$ symmetric quantile levels $\tau$):
  $\text{WIS}(F, y) = \frac{1}{K + 1/2}\left(\frac{1}{2}|y - q_{0.5}| + \sum_{k=1}^K \frac{\alpha_k}{2}\text{IS}_{\alpha_k}(l_k, u_k, y)\right) = \frac{1}{K + 1/2}\sum_{\tau} \text{QS}_\tau(q_\tau, y)$,
  where $\text{QS}_\tau(q, y) = (\mathbf{1}\{y < q\} - \tau)(q - y)$.
  WIS has no EDF/fair distinction and reduces to $|y - q_{0.5}|$ when $K = 0$.

## Multivariate Trajectory Scores (`d × m` matrix $X$, vector $y$)

- **Energy score (Gneiting et al. 2008).**
  $\widehat{\text{ES}}_{\text{EDF}} = \frac{1}{m}\sum_i \|X_i - y\| - \frac{1}{2m^2}\sum_{i,j} \|X_i - X_j\|$ (replace $m^2$ by $m(m - 1)$ for fair).
  `es` is strictly proper and reduces to `crps` when $d = 1$, yet is dominated by marginals and only moderately sensitive to correlation (Pinson & Tastu 2013).
- **Variogram score (Scheuerer & Hamill 2015).**
  $\text{VS}_p(X, y) = \sum_{k,l} w_{kl}\left(|y_k - y_l|^p - \frac{1}{m}\sum_i |X_{k,i} - X_{l,i}|^p\right)^2$ (default $p = 0.5$, uniform $w_{kl} = 1$, no EDF/fair split).
  `vs` detects misspecified correlation sharply, yet is proper rather than strictly proper and is invariant to adding a constant shift $c$ to every component.
- Always report `es`, `vs`, and marginal `crps` together, plus cumulative-sum `crps` on aggregated horizons or locations.

## Scale Transformation (Bosse et al. 2023)

- Transform predictions and observations **before** scoring: $\text{CRPS}(\log(1 + X), \log(1 + y))$ and $\text{ES}(\log(1 + X), \log(1 + y))$.
- Never take $\log(\text{CRPS}(X, y))$ or average $\log(\text{CRPS}_i)$.
- Reference: Bosse et al. (2023), *PLOS Comput Biol* 19(8):e1011393, doi:10.1371/journal.pcbi.1011393.

## Relative Scores and Forecaster's Dilemma

- **Average first, then normalise** (Pohle, Resin, Lerch & Bracher 2026, `arXiv:2612.07524`):
  $\text{rS}(m, b) = \bar{S}(m) / \bar{S}(b)$ over strictly matched targets $\mathcal{T}_m \cap \mathcal{T}_b$.
- Never take arithmetic or geometric means of pointwise ratios $S(m_i, y_i) / S(b_i, y_i)$: arithmetic means favour the baseline and induce hedging, and geometric means worsen incentive distortion and break at zero scores.
- Hub pairwise-tournament relative skill (geometric mean, across comparator models, of ratios of mean scores on overlapping sets) also averages first and is valid.
- **Forecaster's dilemma** (Lerch et al. 2017, *Stat Sci* 32(1):106–120): never slice proper scores by realised outcomes (such as realised peaks).
  Define strata strictly from origin-time information or a pre-specified calendar rule; use threshold-weighted scores (`twcrps`, `twes`, `twvs`; Allen 2024) to focus on extremes.

## Calibration Metrics for Discrete Counts

- **Empirical coverage.** Check central 50% and 90% intervals (type-7 quantile reference; quantile-type-free mid-PIT intervals `[0.25, 0.75]` and `[0.05, 0.95]` are equivalent).
- **Discrete bias** (Funk et al. 2019): $1 - (P(X \le y) + P(X \le y - 1))$, where positive values mean overprediction.
- **Non-randomised discrete PIT** (Czado, Gneiting & Held 2009): for $u \in (0, 1)$, $F(u \mid y) = 0$ if $u \le P(X \le y - 1)$, $1$ if $u \ge P(X \le y)$, and $(u - P(X \le y - 1)) / (P(X \le y) - P(X \le y - 1))$ in between, with $F(0 \mid y) = 0$ and $F(1 \mid y) = 1$.
  Averaging $F(u \mid y_i)$ over targets gives a deterministic decile histogram that is flat ($0.10$ per bin) under exact calibration.
