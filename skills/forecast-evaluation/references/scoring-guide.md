# Scoring Guide and Common Pitfalls

All scoring rules below follow the lower-is-better (negative orientation) convention ([Gneiting & Raftery 2007](https://doi.org/10.1198/016214506000001437)).

## Univariate Proper Scores

- **CRPS (ensemble of $m$ draws $x_1, \dots, x_m$ at observation $y$).**
  - EDF estimator (`1/m^2` spread divisor, matching `ScoringRules.crps`):
    $\widehat{\text{CRPS}}_{\text{EDF}} = \frac{1}{m}\sum_i |x_i - y| - \frac{1}{2m^2}\sum_{i,j} |x_i - x_j|$.
  - Fair estimator (`1/(m(m - 1))` spread divisor):
    $\widehat{\text{CRPS}}_{\text{fair}} = \frac{1}{m}\sum_i |x_i - y| - \frac{1}{2m(m-1)}\sum_{i \neq j} |x_i - x_j|$.
  - Use the fair estimator whenever compared models have different draw counts $m$.
- **Weighted Interval Score (WIS, [Bracher et al. 2021](https://doi.org/10.1371/journal.pcbi.1008618)).**
  Let $q_{0.5}$ be the median and $[l_k, u_k]$ be $K$ central intervals at nominal coverage $1 - \alpha_k$, matching $2K + 1$ symmetric quantile levels $\tau$.
  Define the interval score $\text{IS}_{\alpha_k}(l_k, u_k, y) = (u_k - l_k) + \frac{2}{\alpha_k}(l_k - y)\mathbf{1}\{y < l_k\} + \frac{2}{\alpha_k}(y - u_k)\mathbf{1}\{y > u_k\}$.
  Its three additive terms measure dispersion (`u_k - l_k`), overprediction (`y < l_k`), and underprediction (`y > u_k`), which carry linearly into WIS.
  Define $\text{QS}_\tau(q, y) = (\mathbf{1}\{y < q\} - \tau)(q - y)$.

  ```text
  WIS(F, y) = (1 / (K + 0.5)) * (0.5 * |y - q_0.5| + sum_k (alpha_k / 2) * IS_{alpha_k}(l_k, u_k, y))
            = (1 / (K + 0.5)) * sum_tau QS_tau(q_tau, y)
  ```

  WIS has no EDF/fair distinction and reduces to $|y - q_{0.5}|$ when $K = 0$.
  WIS approaches CRPS as $K$ increases only on equally spaced quantile levels $\tau_j = j / (2K + 2)$, not on standard hub interval sets.

## Multivariate Trajectory Scores (`d × m` matrix $X$, vector $y$)

- **Energy score ([Gneiting et al. 2008](https://doi.org/10.1007/s11749-008-0114-x)).**
  The EDF estimator is `mean_i ||X_i - y|| - (1 / (2 m^2)) sum_{i,j} ||X_i - X_j||`, replacing `m^2` by `m(m - 1)` for the fair version.
  `es` is strictly proper and reduces to `crps` when $d = 1$.
  Marginals still dominate `es`, so it is only moderately sensitive to correlation (Pinson & Tastu 2013).
- **Variogram score ([Scheuerer & Hamill 2015](https://doi.org/10.1175/MWR-D-14-00269.1)).**
  The score is `sum_{k,l} w_{kl} (|y_k - y_l|^p - mean_i |X_{k,i} - X_{l,i}|^p)^2`, using $p = 0.5$ and $w_{kl} = 1$ by default with no EDF/fair split.
  `vs` detects misspecified correlation sharply.
  It is proper rather than strictly proper and is invariant to adding a constant shift $c$ to every component.
- Always report `es`, `vs`, and marginal `crps` together, plus cumulative-sum `crps` on aggregated horizons or locations.

## Scale Transformation (Bosse et al. 2023)

- Transform predictions and observations **before** scoring: $\text{CRPS}(\log(1 + X), \log(1 + y))$ and $\text{ES}(\log(1 + X), \log(1 + y))$.
- Never take $\log(\text{CRPS}(X, y))$ or average $\log(\text{CRPS}_i)$.
- Reference: Bosse et al. (2023), *PLOS Comput Biol* 19(8):e1011393, [doi:10.1371/journal.pcbi.1011393](https://doi.org/10.1371/journal.pcbi.1011393).

## Relative Scores and Forecaster's Dilemma

- **Average first, then normalise** ([Pohle, Resin, Lerch & Bracher 2026](https://arxiv.org/abs/2612.07524)):
  $\text{rS}(m, b) = \bar{S}(m) / \bar{S}(b)$ over strictly matched targets $\mathcal{T}_m \cap \mathcal{T}_b$.
- Never take arithmetic or geometric means of pointwise ratios $S(m_i, y_i) / S(b_i, y_i)$: arithmetic means favour the baseline and induce hedging, and geometric means worsen incentive distortion and break at zero scores.
- Hub pairwise-tournament relative skill (geometric mean, across comparator models, of ratios of mean scores on overlapping sets) also averages first and is valid.
- **Forecaster's dilemma** ([Lerch et al. 2017](https://doi.org/10.1214/16-STS588), *Stat Sci* 32(1):106–120): never slice proper scores by realised outcomes (such as realised peaks).
  Define strata strictly from origin-time information or a pre-specified calendar rule.
  Use threshold-weighted scores (`twcrps`, `twes`, `twvs`, [Allen 2024](https://doi.org/10.18637/jss.v110.i08)) to focus on extremes.

## Calibration Metrics for Discrete Counts

- **Empirical coverage.** Check central 50% and 90% intervals using type-7 quantiles as reference.
  Quantile-type-free mid-PIT intervals `[0.25, 0.75]` and `[0.05, 0.95]` are equivalent.
- **Discrete bias** ([Funk et al. 2019](https://doi.org/10.1371/journal.pcbi.1006785)): $1 - (P(X \le y) + P(X \le y - 1))$, where positive values mean overprediction.
- **Non-randomised discrete PIT ([Czado, Gneiting & Held 2009](https://doi.org/10.1111/j.1541-0420.2009.01191.x)).**
  Set $F(0 \mid y) = 0$ and $F(1 \mid y) = 1$.
  For $u \in (0, 1)$, set $F(u \mid y) = 0$ when $u \le P(X \le y - 1)$ and $1$ when $u \ge P(X \le y)$.
  Interpolate linearly as $(u - P(X \le y - 1)) / (P(X \le y) - P(X \le y - 1))$ between those bounds.
  Averaging $F(u \mid y_i)$ over targets gives a deterministic decile histogram that is flat ($0.10$ per bin) under exact calibration.
