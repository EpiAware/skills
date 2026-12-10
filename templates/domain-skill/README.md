# Domain Skill Template

Every epidemiological modelling skill in `EpiAware/skills` lives under `skills/<domain>/` and follows this five-stage progressive-disclosure template.

## Directory Layout

```text
skills/<domain>/
├── SKILL.md                              # <= 50 lines router; portable frontmatter only
├── references/
│   ├── 01-scope-and-audit.md             # Stage 1: target estimand, data audit, regime tree
│   ├── 02-specification-and-scaling.md   # Stage 2: process vs observation, scaling, fixture list
│   ├── 03-verify-canonical.md            # Stage 3: isolated verification, commit-before-reveal
│   ├── 04-fit-and-diagnose.md            # Stage 4: prior checks, diagnostics, visual PPCs, scaling
│   ├── 05-report-and-handoff.md          # Stage 5: honest checklist, limitations, downstream handoff
│   └── ...                               # Concise domain checklists and pitfall notes
└── assets/
    └── fixtures/
        ├── README.md                     # Schema and scenario descriptions (zero ground truth)
        ├── SHA256SUMS                    # Generated via `EpiAwareSkills.write_sha256sums`
        ├── data/                         # Observable CSVs + regime manifest (zero ground truth)
        └── reference/
            ├── tier1/                    # Deterministic checks at off-truth points + delta-LL
            └── tier2/                    # Reference estimates, SEs, bands, negative controls
```

## Non-Negotiable Rules

1. Keep `SKILL.md` under 50 lines with portable frontmatter only (`name`, `description`, `license`).
2. Write `description` in the third person with explicit negative triggers ("Do not use when...").
3. Never place a nested `SKILL.md` or `name:`/`description:` frontmatter inside `references/`.
4. Link every file in `references/` directly from `SKILL.md` (one level deep) with an explicit read trigger.
5. Enforce stage order across all clients via `<domain>-analysis-log.md` in the user's workspace.
6. Keep core stages 100% language-, package-, and inference-neutral with zero Julia or Python user dependency.
7. Keep package API guidance out of problem skills and point opt-in EpiAware users to the standalone `epiaware-packages` skill in Stages 02 and 04.
8. Check algorithmic and statistical scaling across cases, time points, lags, and strata in Stages 02 and 04 without raw wall-clock speed benchmarks or GPU/AD checks.
9. Use UK English, one sentence per line, no trailing whitespace, and no banned filler words.

## Scaffolding and Manifest Sync

Generate a new domain skill skeleton, test stub, and docs page with `EpiAwareSkills.scaffold_skill("my-domain")`.
Regenerate `.claude-plugin/marketplace.json` deterministically with `EpiAwareSkills.sync_skill_manifests()`.
After rebasing a skill branch onto `main`, rerun `EpiAwareSkills.sync_skill_manifests()` to resolve marketplace manifest drift cleanly in one command.
`lint_skills_repo()` fails in CI when `.claude-plugin/marketplace.json` is out of sync with `skills/` or `Project.toml`.
