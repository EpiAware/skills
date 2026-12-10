# [Skills Overview](@id skills-overview)

`EpiAware/skills` ships focused skills covering end-to-end real-time epidemiological analysis plus optional EpiAware and Julia tooling.
Every core modelling skill stays neutral across programming languages, packages, and inference methods.

## Skill Catalogue

| Skill | Role | Literature grounding | Static fixtures |
| :--- | :--- | :--- | :--- |
| `modelling-workflow` | Orchestrate multi-source compositional modelling | Abbott et al. (2026), Gelman et al. (2020) | None (orchestrator) |
| `linelist-data-audit` | Audit, clean, and de-identify raw linelists | Abbott et al. (2026), Badker et al. (2021), Charniga et al. (2024) | `L1`–`L3` |
| `delay-distribution` | Estimate and report linelist delays | Charniga et al. (2024) | `C1`–`C4`, `F1e`, `F5` |
| `transmission-pairs` | Estimate SI, GI, and presymptomatic fractions from pairs and clusters | Charniga et al. (2024) Table 3, Lehtinen et al. (2021) | `P1`–`P3` |
| `growth-rate-estimation` | Estimate growth rates `r(t)` and convert to `R(t)` | Wallinga and Lipsitch (2007), Parag et al. (2022) | `G1`–`G3` |
| `rt-estimation` | Estimate time-varying reproduction numbers | Gostic et al. (2020) | `R1`–`R4` |
| `nowcasting` | Correct right-truncated reporting triangles | Reporting-triangle methods | `N1`–`N3` |
| `epidemic-forecasting` | Generate multi-horizon probabilistic forecasts | Funk et al. (2019), Abbott et al. (2020), Cramer et al. (2022) | `F1`–`F3` |
| `forecast-evaluation` | Visualise and score probabilistic forecasts | Pohle et al. (2026), Lerch et al. (2017) | `E0`–`E3` |
| `severity-estimation` | Estimate delay-adjusted CFR, HFR, and IFR | Garske et al. (2009), Ghani et al. (2005) | `S1`–`S3` |
| `epiaware-packages` | Route opt-in users to EpiAware Julia packages | Live `stable/` or `dev/` docs and `@doc` lookup | None |
| `julia-workflow` | Opt-in `juliaup`, projects, and `AgentREPL.jl` | MCP consent rules | None |
| `epiaware-contributing` | Signpost EpiAware Julia package standards | `EpiAwarePackageTools.jl`, ColPrac | None |

## End-to-End Handoffs

The `modelling-workflow` orchestrator coordinates the epidemiological skills through explicit file contracts without coupling their implementations.

- `linelist-data-audit` exports UTC-normalised audited linelists, deterministic cleaning ledgers, and provenance metadata upstream of modelling skills.
- `delay-distribution` exports 0-indexed observation PMFs, 1-indexed generation-time PMFs, and posterior parameter draws.
- `transmission-pairs` estimates serial and generation intervals from pair and cluster data and exports 1-indexed `GI` PMFs and posterior draws for `rt-estimation`.
- `growth-rate-estimation` estimates `r(t)` and doubling times, consumes optional completeness curves or 1-indexed generation intervals, and exports growth-rate draws.
- `nowcasting` consumes optional prior delay estimates and exports completed-count draws or completeness CDFs.
- `rt-estimation` consumes generation-time and observation-delay PMFs plus right-truncation completeness or nowcast draws.
- `epidemic-forecasting` separates historical estimation from forward projection dynamics and exports joint multi-horizon forecast trajectories.
- `forecast-evaluation` scores and visualises forecast and nowcast trajectories handed off from `epidemic-forecasting`, `growth-rate-estimation`, `rt-estimation`, and `nowcasting`.
- `severity-estimation` consumes onset-to-death and onset-to-recovery delay draws from `delay-distribution` and exports calibrated severity summaries and draws.

## Shared Five-Stage Template

Every modelling skill places a short router in `skills/<domain>/SKILL.md` with one-level-deep stage files in `references/`.
No nested `SKILL.md` files exist, preventing out-of-order triggering across Claude Code, Antigravity, and `agentskills.io` clients.
An analysis log (`<domain>-analysis-log.md`) in the user's project enforces stage ordering across every client.
Problem skills stay strictly tool-neutral and point opt-in EpiAware users to the standalone `epiaware-packages` skill in Stages 2 and 4.
