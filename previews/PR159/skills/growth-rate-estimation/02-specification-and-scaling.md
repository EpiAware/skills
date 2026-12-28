# Stage 2: Specification and Scaling

Requires `## Stage 1` logged in `growth-rate-analysis-log.md`. Separate the latent growth-rate model, observation likelihood, right-truncation adjustment, and optional `r(t)`-to-`R(t)` conversion before writing estimator code.

## 1. Latent Growth-Rate Dynamics
- Define log expected incidence `eta_t = log(mu_t)` and discrete daily growth rate `r_t = eta_t - eta_{t-1}` (or `d/dt log mu(t)` for continuous splines and Gaussian processes).

- State the smoothness prior explicitly, such as a second-order random walk on `eta_t` (`r_t - r_{t-1} ~ Normal(0, sigma_r)`), a penalised spline, or a Matérn Gaussian process.

- Avoid naive rolling OLS on `log(y_t + c)` because additive offsets distort low-count slopes and fixed windows lag turning points.

- Avoid unsmoothed day-to-day log ratios `log(y_t / y_{t-1})`, which amplify count noise by `sqrt(2)` and break at zero counts.

## 2. Observation Model and Completeness
- Use a negative-binomial (NB2) likelihood `Var(y_t) = mu_t + mu_t^2 / phi` by default for surveillance counts unless empirical dispersion checks justify Poisson.

- Incorporate calendar day-of-week effects multiplicatively on `mu_t` whenever Stage 1 detects a 7-day reporting cycle.

- For real-time right-truncated counts, model observed expectations as `mu_t * F_t` inside the likelihood or propagate completed-count posterior draws from `nowcasting`.

- Never divide raw counts by `F_t` before fitting, because `y_t / F_t` inflates tail variance and breaks count likelihoods.

## 3. Discrete Wallinga and Lipsitch Conversion
- When converting `r(t)` to `R(t)` under locally exponential growth, use the exact discrete moment-generating function from [Wallinga and Lipsitch (2007)](https://doi.org/10.1098/rspb.2006.3754) with 1-indexed generation-interval PMF `g_l`: `R(t) = 1 / sum_{l=1..L} g_l * exp(-r(t) * l)`.

- Verify whether the quasi-exponential assumption holds near rapid turning points; if growth changes faster than the generation interval, route to full renewal modelling in [rt-estimation](https://github.com/EpiAware/skills/tree/main/skills/rt-estimation).

- Propagate joint uncertainty over both `r(t)` draws and generation-interval PMF draws when available, rather than plugging in point estimates.

- For doubling and halving times `T_d(t) = ln(2) / r(t)`, report `r(t)` directly whenever the 95% interval spans zero instead of reporting discontinuous signed intervals across `+-Inf`.

## 4. Computational Scaling and Optional EpiAware Packages
- Check scaling in series length `T`, calendar covariates, and spatial or age strata `S`, preferring banded or sparse linear algebra for long random-walk or spline systems.

- Keep the workflow neutral across Julia, R, Stan, and other modelling languages.

- If the user opts into EpiAware Julia packages for latent-process composition or inference, consult `epiaware-packages` (`composable-time-series.md` for the growth process, and `reproduction-number.md` to convert growth to a reproduction number).

Log `## Stage 2` in `growth-rate-analysis-log.md`: latent growth model, observation likelihood, completeness handling, scaling plan, and required fixtures.
