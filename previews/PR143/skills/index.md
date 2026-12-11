# Skills Catalogue

This page lists every shipped skill in `EpiAware/skills` with a direct link to its source `SKILL.md` so documentation never drifts from the installed skill routers. Installation commands live on the [home page](../index.md), and the static verification protocol is explained in [Verification architecture](/explanation/verification-architecture#fixtures-overview).

## Modelling and Orchestrator Skills

Every modelling skill is neutral across programming languages, packages, and inference methods, with zero Julia or Python runtime requirement for skill users.

| Skill                                                                                                           | Purpose                                                                                                      | Literature grounding                                               | Fixtures               |
|:--------------------------------------------------------------------------------------------------------------- |:------------------------------------------------------------------------------------------------------------ |:------------------------------------------------------------------ |:---------------------- |
| [`modelling-workflow`](https://github.com/EpiAware/skills/blob/main/skills/modelling-workflow/SKILL.md)         | Orchestrate multi-source compositional workflows and handoffs                                                | Abbott et al. (2026), Gelman et al. (2020)                         | None (orchestrator)    |
| [`linelist-data-audit`](https://github.com/EpiAware/skills/blob/main/skills/linelist-data-audit/SKILL.md)       | Audit, clean, and de-identify raw linelists upstream of modelling                                            | Abbott et al. (2026), Badker et al. (2021), Charniga et al. (2024) | `L1`–`L3`              |
| [`delay-distribution`](https://github.com/EpiAware/skills/blob/main/skills/delay-distribution/SKILL.md)         | Estimate and report censored and truncated linelist delays                                                   | Charniga et al. (2024)                                             | `C1`–`C4`, `F1e`, `F5` |
| [`transmission-pairs`](https://github.com/EpiAware/skills/blob/main/skills/transmission-pairs/SKILL.md)         | Estimate serial intervals, generation intervals, and presymptomatic fractions                                | Charniga et al. (2024) Table 3, Lehtinen et al. (2021)             | `P1`–`P3`              |
| [`growth-rate-estimation`](https://github.com/EpiAware/skills/blob/main/skills/growth-rate-estimation/SKILL.md) | Estimate exponential growth rates `r(t)` and convert to `R(t)`                                               | Wallinga and Lipsitch (2007), Parag et al. (2022)                  | `G1`–`G3`              |
| [`rt-estimation`](https://github.com/EpiAware/skills/blob/main/skills/rt-estimation/SKILL.md)                   | Estimate time-varying reproduction numbers with delay and truncation adjustment                              | Gostic et al. (2020)                                               | `R1`–`R4`              |
| [`nowcasting`](https://github.com/EpiAware/skills/blob/main/skills/nowcasting/SKILL.md)                         | Correct right-truncated reporting triangles and reporting-delay shifts                                       | Reporting-triangle methods                                         | `N1`–`N3`              |
| [`epidemic-forecasting`](https://github.com/EpiAware/skills/blob/main/skills/epidemic-forecasting/SKILL.md)     | Generate calibrated multi-horizon probabilistic forecast trajectories                                        | Funk et al. (2019), Abbott et al. (2020), Cramer et al. (2022)     | `F1`–`F3`              |
| [`forecast-evaluation`](https://github.com/EpiAware/skills/blob/main/skills/forecast-evaluation/SKILL.md)       | Visualise and score probabilistic forecasts and nowcasts                                                     | Pohle et al. (2026), Lerch et al. (2017)                           | `E0`–`E3`              |
| [`severity-estimation`](https://github.com/EpiAware/skills/blob/main/skills/severity-estimation/SKILL.md)       | Estimate delay-adjusted case, hospitalisation, and infection fatality ratios from aggregate or linelist data | Garske et al. (2009), Ghani et al. (2005)                          | `S1`–`S3`              |

## Optional Julia and EpiAware Tooling Skills

Three optional skills support Julia environments, EpiAware package lookup, and package contributors without intruding on tool-neutral modelling workflows.

| Skill                                                                                                         | Purpose                                                                                  | Key safeguards                                                                              |
|:------------------------------------------------------------------------------------------------------------- |:---------------------------------------------------------------------------------------- |:------------------------------------------------------------------------------------------- |
| [`epiaware-packages`](https://github.com/EpiAware/skills/blob/main/skills/epiaware-packages/SKILL.md)         | Route opt-in Julia users to the right EpiAware package and live `stable/` or `dev/` docs | Three-step live lookup (`llms.txt`/docs, `Pkg.status()`, `@doc`); zero mirrored API tables  |
| [`julia-workflow`](https://github.com/EpiAware/skills/blob/main/skills/julia-workflow/SKILL.md)               | Guide opt-in `juliaup`, `--project=.` discipline, and warm `AgentREPL.jl` setup          | Explicit user consent before any install or MCP registration; zero auto-started MCP configs |
| [`epiaware-contributing`](https://github.com/EpiAware/skills/blob/main/skills/epiaware-contributing/SKILL.md) | Signpost EpiAware Julia package boundaries, `EpiAwarePackageTools.jl`, and ColPrac norms | Maps all twelve composable packages, `EpiAwareADTools.jl`, and managed QA conventions       |

## End-to-End Handoffs

The `modelling-workflow` orchestrator coordinates domain skills through explicit file contracts without coupling their implementations.
- `linelist-data-audit` exports UTC-normalised audited linelists, cleaning ledgers, and provenance metadata upstream of modelling skills.

- `delay-distribution` and `transmission-pairs` export 0-indexed observation PMFs, 1-indexed generation-time PMFs, and posterior parameter draws for downstream inference.

- `nowcasting` exports completed-count draws or completeness CDFs consumed by `growth-rate-estimation`, `rt-estimation`, and `epidemic-forecasting`.

- `growth-rate-estimation`, `rt-estimation`, `nowcasting`, and `epidemic-forecasting` hand off uncertainty-preserving trajectory archives to `forecast-evaluation`.

- `severity-estimation` consumes onset-to-death and onset-to-recovery delay draws from `delay-distribution` and exports calibrated severity summaries and draws.

## How a Skill Runs

Each modelling skill loads only its short `SKILL.md` router first and opens stage guides under `references/` one step at a time. An analysis log (`<domain>-analysis-log.md`) in the user's workspace enforces the five-stage order from data audit through commit-before-reveal canonical verification, real-data fitting, and honest checklist reporting. When a user opts into EpiAware Julia packages, modelling skills point to `epiaware-packages` rather than embedding package API tables.
