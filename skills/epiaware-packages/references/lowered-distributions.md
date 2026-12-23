# `LoweredDistributions.jl`

<!-- generated:start -->
A distribution-lowering hub: `lower` maps a `Distributions.Distribution` onto a backend-agnostic dynamical-systems representation.

- Docs: `https://lowereddistributions.epiaware.org/stable/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/LoweredDistributions.jl` (MIT licence).
- Registered version: `0.1.0`; check yours with `Pkg.status("LoweredDistributions")`, and look names up with `@doc` and `names(LoweredDistributions)`.
- Extensions load with `using AlgebraicPetri`, `using Catalyst`, `using ComposedDistributions`, `using ConvolvedDistributions`, `using JumpProcesses` or `using SciMLBase`.
<!-- generated:end -->

## When to Use It

For turning delays and pathways into the stages of an ODE, jump, or Markov chain model.
Use `ComposedDistributions.jl` to define the pathway and `ComposableRecurrences.jl` for discrete-time renewal models.

- `lower(d)` picks the simplest form for a delay, and `lower(d, PhaseType)` always gives a `PhaseType`.
- `lower(tree, CTMC)` turns a pathway into a Markov chain, and `lower(tree, Expectation)` into expected daily counts.
- `LoweredDistributions.ode_problem`, `jump_problem`, `petri_net`, and `reaction_system` build models for other packages.
- `LoweredDistributions.absorption_probability(m, outcome, t)` gives the chance of a named outcome of a `CTMC` by time `t`, or ever without `t`; `lower(tree, CTMC)` merges the outcomes into one.

## Gotchas

- Written for `0.2`, not released when this card was written.
- `phase_type(d)` is now `lower(d)` or `lower(d, PhaseType)`, and `update` is `with_parameters`; Julia `1.12` is the minimum.
- A `PhaseType` that can never finish is an error, and so is a stage rate of zero or below.
- Each target loads with its package: `using SciMLBase`, `using JumpProcesses`, `using Catalyst`, or `using AlgebraicPetri`.
