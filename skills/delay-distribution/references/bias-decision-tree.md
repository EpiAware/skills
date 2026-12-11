# Bias Decision Tree for Epidemiological Delay Distributions

Adapted from Charniga et al. (2024, Fig 3 and Table 1, [doi:10.1371/journal.pcbi.1012520](https://doi.org/10.1371/journal.pcbi.1012520), CC0 public domain).
See also [Park et al. (2024)](https://doi.org/10.1101/2024.01.12.24301247) for a formal taxonomy of dynamical bias, right truncation, and double interval censoring across delay methods.
Always model the forward delay distribution directly when primary and secondary event dates are available.

## Decision Tree

```mermaid
flowchart TD
    A["Linelist delay data"] --> B{"Exact continuous timestamps?"}
    B -- "No (dates or windows, w >= 1)" --> C["Always adjust for double interval censoring"]
    B -- "Yes (w -> 0)" --> D["Continuous survival or truncation likelihood"]
    C --> E{"How were cases ascertained?"}
    D --> E
    E -- "Primary event (prospective cohort)" --> F{"All primary cases followed past max delay?"}
    F -- "Yes (closed follow-up)" --> G["Double interval censoring only (no truncation)"]
    F -- "No (cutoff T before all events occur)" --> H["Double interval censoring + right censoring: ccdf(primary_censored, T - P_L)"]
    E -- "Secondary event (retrospective surveillance)" --> I{"Data closed well past max delay?"}
    I -- "Yes (e.g. > max delay after last primary)" --> G
    I -- "No (ongoing or recently closed at T)" --> J["Forward double interval censoring + right truncation at T - P_L"]
    J --> K{"Wide primary windows (w_P >= 3d) under rapid growth?"}
    K -- "No (e.g. daily w_P = 1)" --> L["Uniform primary + forward truncation (never add exp(-r*x))"]
    K -- "Yes (|r| * w_P >= 0.5)" --> M["Exponentially tilted primary on [0, w_P] + forward truncation"]
```

## Key Rules from Charniga Table 1

- Even when both events are reported on single calendar days ($w_P = w_S = 1$), exact times within each day are unknown.
  Never substitute single censoring or `+0.5` midpoint rules.
- Decide whether right truncation or right censoring applies from when data collection closed relative to the upper tail of the delay.
  Never decide truncation from the calendar year of analysis.
- Distinguish right censoring from right truncation by ascertainment direction.
  - Primary-ascertained cohorts retain cases whose secondary event has not occurred by cutoff $T$.
    Include them via `ccdf(primary_censored(dist, pe), T - P_L)` and do not divide observed records by `cdf(pc, T - P_L)`.
  - Secondary-ascertained surveillance omits cases with $t_2 > T$.
    Condition observed records on $t_2 \le T$ by dividing by `cdf(pc, T - P_L)` after clipping partial final bins at `min(s_upper, T)`.
- **Never double-adjust**: Under exponential epidemic growth ($r > 0$), forward conditioning on primary time $t_1$ with right truncation already removes dynamical bias (up to a negligible within-day tilt when $w_P = 1$).
  For backward-only data observed without conditioning on primary time, the backward density scales as $b(\tau) \propto f(\tau) e^{-r\tau}$ under growth rate $r$.
  Applying both forward right truncation and backward dynamical weighting $e^{-r x}$ over-adjusts and severely overestimates the mean delay (`+40%` on `C4`).
- **Continuous-time models**: If your application records exact continuous times ($w_P, w_S \to 0$), reduce the doubly interval-censored likelihood to continuous density, survival, or right-truncated density without binning.
- **Linked epidemiological delays**: When incubation, latent, generation, and serial intervals arise from a shared infection process, see `transmission-pairs` (`pair-methodology.md`) and [Jamieson et al. (2026)](https://doi.org/10.64898/2026.09.21.26363521) for an optional joint event-time approach rather than independent deconvolution.
