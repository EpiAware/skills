<!-- epiaware-standards:start MANAGED by EpiAwarePackageTools.scaffold -->

# EpiAwareSkills

Standards and how-to live in the docs, not here.

- [Ecosystem design](https://epiaware.org/approaches/) — why composition, what is wanted from it, and the approaches being explored.
- [Package standards](https://epiawarepackagetools.epiaware.org/stable/reference/standards)
- [Test infrastructure](https://epiawarepackagetools.epiaware.org/stable/explanation/test-infrastructure)
- [Infrastructure and template sync](https://epiawarepackagetools.epiaware.org/stable/explanation/infrastructure)
- [EpiAwareSkills documentation](https://epiaware.org/skills)
- [EpiAware](https://epiaware.org)
- [ColPrac](https://github.com/SciML/ColPrac)
<!-- epiaware-standards:end -->

## External Agent and Swarm Handover

Follow [Roadmap #49](https://github.com/EpiAware/skills/issues/49) and the repository's GitHub Milestones and labels to pick up work cleanly.

### Dispatch Protocol

1. Query unblocked parallel issues in the earliest open milestone with `gh issue list -R EpiAware/skills --state open --milestone "<phase>" --label parallel-safe --search "no:assignee"`.
2. Self-assign the issue, comment `claimed`, and create an isolated worktree at `worktrees/<issue>-<slug>`.
3. Start a `touches-shared-core` issue only when `gh pr list -R EpiAware/skills --label touches-shared-core --state open` is empty.
4. Skip any `blocked` issue until every `Blocked by #N` issue in its body is closed.
5. After rebasing onto `origin/main`, regenerate mechanical artefacts (`SHA256SUMS`, pinned `SKILL.md` digests, generated manifests, `docs/pages.jl`) instead of hand-merging them.
6. Verify `Pkg.test()`, `lint_skills_repo()`, and `docs/make.jl --skip-notebooks` (when docs change), answer any review-bot threads, link `#49`, and tick `#49` on merge.

### Repository Invariants

- Core modelling skills remain strictly language-, package-, and inference-neutral with zero Julia or Python dependency for skill users.
- Zero `.py` files and zero shipped `mcp_config.json` or `.mcp.json` files exist anywhere in the repository.
- Use `Wren.jl` (`https://github.com/JuliaBayes/Wren.jl`) in `dev/calibration/` for Julia-side Bayesian fixture calibration scripts (kept outside default CI).
- Keep every skill as a flat `skills/<name>/SKILL.md` router (`<= 50` lines, portable `agentskills.io` frontmatter) with one-level-deep `references/`, `<domain>-analysis-log.md` gates, and no nested `SKILL.md`.
- Keep canonical fixtures two-tier (`assets/fixtures/{data,reference/tier1,reference/tier2,SHA256SUMS}`) with off-truth Tier 1 checks, multi-paradigm Tier 2 recovery, negative controls, and commit-before-reveal logging.
- Keep ground-truth values strictly inside `reference/tier2/` (enforced by truth-leak tests) and pin each fixture `SHA256SUMS` digest in its `SKILL.md`.
- Create new skills with `EpiAwareSkills.scaffold_skill` once #50 lands.
- Write all skill and docs prose in UK English, one sentence per line, under 40 words per sentence, with zero `EpiAwarePackageTools.BANNED_README_WORDS`.
