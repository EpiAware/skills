# Stage 2: Specification, Scaling, and Fixture Plan

Requires `## Stage 1` logged in `transmission-pairs-analysis-log.md`. Separate the latent transmission-interval process from the observation and cluster-ascertainment model, loading [pair-methodology.md](pair-methodology.md) for exact equations before writing model code.

## 1. Latent Process and Observation Model
- **Signed daily doubly interval-censored serial interval**: model continuous latent onset times inside recorded windows rather than adding ad-hoc jitter floors ([Martínez et al. 2020](https://doi.org/10.1056/NEJMoa2009040); [andv-linelist-analysis](https://epiforecasts.io/andv-linelist-analysis/dev); [Hart et al. 2022](https://doi.org/10.7554/eLife.70767)). Allow negative support (e.g. Normal, Skew-Normal, or shifted family) whenever presymptomatic spread is plausible.

- **Ambiguous or multiple candidate infectors**: marginalise over candidate infectors with a mixture likelihood rather than picking the nearest or earliest preceding onset ([Vink, Bootsma & Wallinga 2014](https://doi.org/10.1093/aje/kwu209); [Kenah 2011](https://doi.org/10.1093/biostatistics/kxq068)). Plan a sensitivity fit restricting to high-confidence single-infector pairs.

- **Deriving `GI` from `SI` plus incubation period**: specify a joint model using `SI = GI + IP_2 - IP_1` with proper variance propagation rather than substituting `SI` directly for `GI` ([Lehtinen, Ashcroft & Bonhoeffer 2021](https://doi.org/10.1098/rsif.2020.0756)).

- **Epidemic growth and right truncation**: during active outbreak growth, condition on observation before cutoff `T` and separate intrinsic from backward-realised `GI` ([Park, Champredon & Dushoff 2020](https://doi.org/10.1098/rsif.2019.0719); [Champredon & Dushoff 2015](https://doi.org/10.1098/rspb.2015.2026)).

- **Priors**: declare weakly informative priors before inspecting canonical fixtures.

## 2. Algorithmic and Statistical Scaling
- Evaluate per-iteration cost across pair count `N`, candidate multiplicity `K`, and quadrature or Fourier grid size `Q`. Cached daily doubly interval-censored mixtures cost `O(N K)`, and joint `SI` deconvolution costs `O(U Q)` over `U` unique integer lags.

- Check identifiability when `N` is small or most clusters have high ambiguity: compare posterior variance under full-cluster versus high-confidence subsets.

## 3. Canonical Fixture Trigger Table

| Fixture                       | Trigger                                                   |
|:----------------------------- |:--------------------------------------------------------- |
| `P1_signed_dic_pairs`         | Mandatory for every transmission-pair analysis            |
| `P2_ambiguous_multi_infector` | Required when clusters have multiple candidate infectors  |
| `P3_joint_gi_from_si_and_ip`  | Required when deriving `GI` from `SI` and incubation data |

## 4. Optional EpiAware Julia Packages

Keep this specification tool-neutral unless the user chooses Julia and EpiAware packages. When a user opts into EpiAware Julia tooling, route them to `epiaware-packages` (`generation-time.md`, `censored-distributions.md` for dates known to the day, and `convolved-distributions.md` for sums of delays).

Log `## Stage 2` in `transmission-pairs-analysis-log.md`: model families, parameterisation, priors, scaling assessment, required fixtures, and justified skips.
