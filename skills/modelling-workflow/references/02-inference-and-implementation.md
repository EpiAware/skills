# Stage 2: Inference, Computation, and Implementation Choices

Prerequisite: `## Stage 1` in `workflow-log.md` with modularised process and observation DAGs.
Grounded in Sections 3.7–3.8 (Figure 3 and Table 1) of [Abbott et al. (2026)](https://github.com/seabbs/a-workflow-for-infectious-disease-modelling).
Ask the user which language and probabilistic programming tool they prefer before writing code.
If the user opts into EpiAware Julia packages or Julia tooling, load `epiaware-packages` (or [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)) to find a package for each module, and optionally `julia-workflow` (or [julia-workflow](https://github.com/EpiAware/skills/tree/main/skills/julia-workflow)).

## Steps

1. **Assess per-module model complexity**.
   Evaluate parameter dimensionality, strong posterior correlations, discrete versus continuous parameters, growth in latent state dimension over time, and likelihood tractability or differentiability.
   Check whether discrete latent parameters can be marginalised analytically or numerically to unlock gradient-based samplers.
2. **Select an inference method matched to each module**.
   - **Gradient-based MCMC (HMC or NUTS)**: default choice for differentiable continuous models or marginalised discrete models, offering automatic tuning and sharp diagnostics.
     Match automatic differentiation mode to dimension, using forward-mode below roughly 10 parameters and reverse-mode in higher dimensions.
   - **Sampling-based MCMC (Metropolis–Hastings, Gibbs, parallel tempering)**: use when gradients are unavailable or posteriors are multimodal.
   - **Sequential Monte Carlo (SMC, PMCMC, or SMC²)**: use for stochastic state-space models with growing latent dimensions or online updating, watching particle degeneracy and memory growth.
   - **INLA**: use when models reduce to latent Gaussian spatio-temporal structures.
   - **Variational inference (VI or Pathfinder) and MLE or profile likelihood**: use for rapid prototyping or initialising MCMC when prior-bound initialisation fails, noting that approximations can mask specification flaws.
   - **Likelihood-free methods (ABC or synthetic likelihood)**: treat as a last resort when likelihoods are intractable, given heavy compute cost and weak diagnostics.
3. **Plan modular implementation and software hygiene**.
   Prefer one probabilistic programming language across modules where feasible, such as Stan, Turing.jl, PyMC, NumPyro, or NIMBLE.
   Generative probabilistic languages that simulate and differentiate the same model simplify simulation-based validation without separate simulators.
   Structure observation modules as interchangeable components behind explicit interfaces such as latent infection incidence $I_t$, with consistent math-to-code naming, unit tests, and version control.
4. **Lock method-specific convergence diagnostics upfront**.
   - **HMC or NUTS**: require `split-Rhat <= 1.01`, bulk and tail `ESS >= 400`, zero divergent transitions, and healthy *energy Bayesian fraction of missing information* (E-BFMI) with clean energy plots.
   - **SMC or PMCMC**: track particle ESS, weight degeneracy, acceptance rate, and likelihood variance.
   - **VI, INLA, or ABC**: pair ELBO or residual checks with mandatory predictive checks.
   Treat persistent diagnostic failures as a signal to revisit Stage 1 DAGs or Stage 3 parameterisations rather than tuning blindly.

Log `## Stage 2` in `workflow-log.md` with per-module complexity assessment, chosen inference method, software architecture, and required convergence diagnostics, then open [03-specification-and-validation.md](03-specification-and-validation.md).
