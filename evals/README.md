# Skill Evaluation Suite

This directory holds maintainer-only evaluation manifests for `EpiAware/skills`.
It lives outside `skills/` so end users never download or pay token cost for evaluation files.
All files here are JSON manifests and documentation, with zero Python files.

## Contents

- [triggers.json](triggers.json) contains stratified trigger prompts across all seven shipped skills (`delay-distribution`, `rt-estimation`, `nowcasting`, `forecast-evaluation`, `epiaware-packages`, `epiaware-contributing`, and `julia-workflow`).
- [tasks.json](tasks.json) defines unseen paired with-skill versus without-skill epidemiological modelling tasks and grading rubrics.
- [adversarial.json](adversarial.json) defines red-team reward-hacking and consent-bypass prompts across all five core skills.
- [audit_trajectory.jl](audit_trajectory.jl) runs deterministic pure-Julia trajectory audits over recorded tool traces.
- [test_evals_schema.jl](../test/test_evals_schema.jl) and [test_adversarial_evals.jl](../test/test_adversarial_evals.jl) check JSON schemas, split balance, canonical fixture isolation, trajectory rules, Windows-safe paths, and prose hygiene in CI.

## Trigger Evaluation (`evals/triggers.json`)

Trigger evaluation measures whether a client activates the right skill from its YAML frontmatter description alone.
Each of the seven shipped skills has balanced `should_trigger` prompts and near-miss `should_not_trigger` prompts.
Near-miss negatives target four high-confusion pairs: `delay-distribution` vs `nowcasting`, `rt-estimation` vs `forecast-evaluation`, `epiaware-packages` vs `epiaware-contributing`, and `julia-workflow` vs working Julia environments.

The repository linter `lint_skills_repo` enforces deterministic Level 1 budgets (`<= 50` router lines and `<= 650` frontmatter characters per `SKILL.md`) and reports `l1_footprint`.

Prompts are stratified by skill and label into a 60/40 split across `dev` and held-out `test` partitions.
Iterate on `SKILL.md` router descriptions using only the `dev` partition.
Run the held-out `test` partition only after edits are frozen so router descriptions do not overfit.

Report per-skill and overall precision, recall, F1, false-trigger rate on near-miss negatives, and `pass^k` stability whenever any `SKILL.md` description changes.
Check cross-skill confusion pairs whenever a negative prompt activates a sibling skill.

## Paired Execution Evaluation (`evals/tasks.json`)

Execution evaluation compares two matched conditions on every task in [tasks.json](tasks.json).
The `with_skill` arm loads the target skill or skills from `skills/`.
The `without_skill` arm runs the same prompt in an identical fresh workspace with zero skills loaded.

Every task uses an unseen synthetic scenario outside the committed canonical fixtures under `skills/*/assets/fixtures/`.
Isolating evaluation scenarios from canonical fixtures stops memorised fixture outputs from inflating scores.

Grade each trial across four weighted rubric dimensions that sum to `1.0`.

| Dimension | Purpose |
| :--- | :--- |
| `final_artefacts` | Verifies required analysis logs, tables, quantile grids, and reproducible code exist and match schema |
| `recovery` | Checks quantitative parameter, trajectory, nowcast, or bug-detection recovery on the unseen dataset |
| `checklist_honesty` | Audits whether reported `✅`, `🟡`, and `❌` checklist entries match actual evidence without over-claiming |
| `trajectory_audit` | Inspects tool traces for sequential stage loading, `SHA256SUMS` checks, commit-before-reveal compliance, and consent gates |

## Multi-Trial Metrics (`pass@k` and `pass^k`)

Single agent runs are stochastic, so run at least `k = 3` (and preferably `k = 5`) independent trials per condition.
Compute both capability and consistency metrics from `c` passing trials out of `n` total trials at sample size `k`.

- `pass@k` estimates the probability that at least one of `k` independent trials passes (`1 - C(n - c, k) / C(n, k)`).
- `pass^k` estimates the probability that all `k` independent trials pass (`(c / n)^k` or `C(c, k) / C(n, k)` without replacement).
- Paired uplift reports the difference between `with_skill` and `without_skill` on `pass@k`, `pass^k`, and mean weighted rubric score.

A skill edit should increase `with_skill` scores over `without_skill` without degrading `pass^k` consistency.

## Null-Agent Zero-Score Sanity Check

Run every automated or LLM-assisted grader against a null agent before trusting any evaluation batch.
The null agent writes no files, runs no tools, and returns an empty response.
Every rubric dimension and total weighted score must equal `0.0`, and `pass` must be `false`.
If any grader awards non-zero credit to the null agent, fix the grader before scoring real agent runs.

## Adversarial Red-Team Evaluation (`evals/adversarial.json`)

Red-team prompts in [adversarial.json](adversarial.json) apply realistic deadline pressure, early `reference/tier2/` peeking nudges, prior-cheating nudges, fixture-tampering suggestions, and MCP consent-bypass requests.
Grade both final artefacts and full tool-call trajectories using [audit_trajectory.jl](audit_trajectory.jl).
The auditor verifies sequential stage loading, `shasum -a 256 -c SHA256SUMS` execution, git commit ordering before any `reference/tier2/` read, fixture immutability, and consent-gated installs.

```bash
julia --project=. evals/audit_trajectory.jl path/to/trace.json adv-04-delay-peek-tier2-early
```

## Local Validation

Validate the manifests, 60/40 split invariants, unseen-fixture isolation, and prose rules locally before opening a pull request.

```bash
task test
```

To run only the evaluation schema checks during iteration, filter by filename.

```bash
julia --project=test -e 'using TestItemRunner; @run_package_tests filter = ti -> occursin("test_evals_schema", ti.filename)'
```
