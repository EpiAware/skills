# Stage 3: Canonical Static Fixture Verification

Verify the isolated severity module against static canonical fixtures before fitting real surveillance data.
Never inspect `assets/fixtures/reference/tier2/` before committing blind Stage 3 fits to git and `severity-analysis-log.md`.

## Steps

1. **Verify fixture integrity**.
   Confirm `shasum -a 256 assets/fixtures/SHA256SUMS` matches the digest pinned in `SKILL.md`, then run `shasum -a 256 -c SHA256SUMS` inside `skills/severity-estimation/assets/fixtures/`.
   Never modify any file under `assets/fixtures/`.
2. **Run Tier 1 deterministic checks (`assets/fixtures/reference/tier1/`)**.
   Check exact expected resolved cases `u_t` and Poisson `delta_ll` on `S1`, mixture-cure competing-risks `delta_ll` on `S2`, and stratified `delta_ll` plus relative-CFR scaling invariance on `S3` at the off-truth points `theta_a`, `theta_b`, and `theta_c`.
   Nonparametric or latent-variable methods that do not expose a closed-form likelihood must declare that explicitly in `severity-analysis-log.md` and proceed to Tier 2.
3. **Fit triggered fixtures blindly and commit before reveal**.
   Run the unmodified severity module on every triggered CSV under `assets/fixtures/data/` using generic priors recorded in Stage 2.
   Record point estimates, uncertainty intervals, and script paths under `## Stage 3 (Blind)` in `severity-analysis-log.md` and commit them to git.
4. **Reveal Tier 2 references and audit pass criteria**.
   Open `assets/fixtures/reference/tier2/` only after the blind commit is recorded.
   Verify that valid fits meet all Tier 2 `pass_criteria` (recovery z-score, 95% interval coverage, width ratio, and monotone age gradient on `S3`) while confirming your module avoids the documented negative-control failure modes (`D/C`, `D/(D+R)`, and pooled age blindness).
5. **Run a fresh-seed self-simulation check**.
   Simulate one unseen synthetic dataset matching the user's real data structure (strata, censoring rate, and growth rate) and confirm parameter and interval recovery before touching real data.

## Exit Gate

Append `## Stage 3` to `severity-analysis-log.md` with checksum verification, Tier 1 discrepancies, blind commit hash, Tier 2 pass/fail outcomes, and fresh-seed recovery results.
Proceed to Stage 4 only after every triggered fixture passes.
