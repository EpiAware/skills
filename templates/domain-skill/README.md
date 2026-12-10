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
│   ├── epiaware-tools.md                 # Opt-in: EpiAware Julia packages only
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
5. Enforce stage order across all harnesses via `<domain>-analysis-log.md` in the user's workspace.
6. Keep core stages 100% language-, package-, and inference-neutral with zero Julia or Python user dependency.
7. List only EpiAware Julia packages in opt-in `references/epiaware-tools.md`.
8. Check algorithmic and statistical scaling across cases, time points, lags, and strata in Stages 02 and 04 without raw wall-clock speed benchmarks or GPU/AD checks.
9. Use UK English, one sentence per line, no trailing whitespace, and no banned filler words.
