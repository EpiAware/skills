# Skill Routing, Cross-Skill Hazards, and Case-Study Ladder

Route each concrete submodel or audit step to its dedicated skill instead of duplicating domain checklists inside `modelling-workflow`.

## Shipped Skill Routing Table

| Subtask                                    | Skill name               | GitHub fallback URL                                                                                  |
|:------------------------------------------ |:------------------------ |:---------------------------------------------------------------------------------------------------- |
| Pre-modelling linelist audit and cleaning  | `linelist-data-audit`    | [linelist-data-audit](https://github.com/EpiAware/skills/tree/main/skills/linelist-data-audit)       |
| Delay distribution estimation              | `delay-distribution`     | [delay-distribution](https://github.com/EpiAware/skills/tree/main/skills/delay-distribution)         |
| Serial and generation intervals from pairs | `transmission-pairs`     | [transmission-pairs](https://github.com/EpiAware/skills/tree/main/skills/transmission-pairs)         |
| Growth rates and discrete conversion       | `growth-rate-estimation` | [growth-rate-estimation](https://github.com/EpiAware/skills/tree/main/skills/growth-rate-estimation) |
| Reporting-triangle nowcasting              | `nowcasting`             | [nowcasting](https://github.com/EpiAware/skills/tree/main/skills/nowcasting)                         |
| Time-varying $R_t$ estimation              | `rt-estimation`          | [rt-estimation](https://github.com/EpiAware/skills/tree/main/skills/rt-estimation)                   |
| Delay-adjusted severity ratios             | `severity-estimation`    | [severity-estimation](https://github.com/EpiAware/skills/tree/main/skills/severity-estimation)       |
| Multi-horizon probabilistic forecasting    | `epidemic-forecasting`   | [epidemic-forecasting](https://github.com/EpiAware/skills/tree/main/skills/epidemic-forecasting)     |
| Forecast and nowcast scoring               | `forecast-evaluation`    | [forecast-evaluation](https://github.com/EpiAware/skills/tree/main/skills/forecast-evaluation)       |
| Opt-in EpiAware Julia packages             | `epiaware-packages`      | [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)           |
| Opt-in Julia toolchain and MCP             | `julia-workflow`         | [julia-workflow](https://github.com/EpiAware/skills/tree/main/skills/julia-workflow)                 |

As additional domain or tooling skills ship on `main`, add them to this routing table incrementally without altering the four-stage workflow.

## Cross-Skill Double-Counting and Handoff Hazards

Follow the upstream-to-downstream handoff discipline in [Charniga et al. (2024)](https://doi.org/10.1371/journal.pcbi.1012520) and [Gostic et al. (2020)](https://doi.org/10.1371/journal.pcbi.1008409):
- **Delay data double-counting**: never estimate a reporting delay from a linelist and then re-estimate the same delay from a reporting triangle built from those same cases.

- **Double delay or truncation adjustment**: when `rt-estimation` already convolves the reporting delay or multiplies by completeness $F_{\text{rep}}(T - t)$, never feed pre-nowcasted counts into that truncated likelihood.

- **Point-estimate plug-ins**: never pass only posterior median delays or median nowcasts into `rt-estimation`; propagate full joint posterior draws, embed completeness inside the likelihood, or fit a joint model.

- **Indexing mismatches**: keep observation delays lag-0-first (`d = 0..D`) and generation intervals lag-1-first (`g_0 = 0`, `l = 1..L`) across every handoff.

- **Overlapping data in ensembles**: when ensembling independent $R_t$ or forecast models trained on shared surveillance streams, align estimand definitions and downweight overlapping sources.

## Four-Step Case-Study Ladder (Abbott et al. 2026)

Use the paper's four-model progression as a template when expanding an outbreak workflow:
1. **Model 1 (Cases only)**: renewal process ($P_1$ deterministic, $P_2$ Poisson, or $P_3$ Negative Binomial) paired with observation ladder $O_{000}$–$O_{111}$ (ascertainment, delay, noise); constant ascertainment is unidentifiable from cases alone.

2. **Model 2 (Cases + Deaths)**: add deaths with infection-to-death and death-to-registration delays ($O_{010}$); comparing separate fits distinguishes timing shifts (delay error) from transient divergences (ascertainment change) and identifies ascertainment trends.

3. **Model 3 (Cases + Deaths + Wastewater)**: add catchment-weighted wastewater shedding; comparing latent $I_t$ trajectories separates testing drops from shedding or immunity shifts, using Markov melding for sequential integration.

4. **Model 4 (Cases + Transmission Pairs)**: expand to an individual-level branching process DAG to jointly estimate $R_t$ and offspring dispersion $k$ once contact-tracing pairs are available.
