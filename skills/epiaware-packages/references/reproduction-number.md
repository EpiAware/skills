# `ReproductionNumber.jl`

<!-- generated:start -->
Reproduction numbers from growth rates, incidence, compartmental models and offspring data.

- Docs: `https://reproductionnumber.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/ReproductionNumber.jl` (MIT licence).
- Registered version: none yet, so this describes `main`; check yours with `Pkg.status("ReproductionNumber")`, and look names up with `@doc` and `names(ReproductionNumber)`.
- Extensions load with `using LoweredDistributions` or `using SciMLBase`.
<!-- generated:end -->

## When to Use It

For reproduction numbers, conversions to and from growth rates, and whether an outbreak is over.
Use `ComposableTuringIDModels.jl` to estimate reporting delays at the same time.

- `reproduction_number(GrowthRate(gt), r)` and `growth_rate(GrowthRate(gt), R)` convert between growth and reproduction number.
- `reproduction_number(Instantaneous(gt; window = 7), cases; history)` estimates it each day, and returns distributions; `Case` gives the cohort version.
- `reproduction_number(Incidence(gt), Rt; history)` runs the other way, from the reproduction number to expected cases.
- `reproduction_number(NextGeneration(V), F)` uses a compartmental model's exits `V` and new infections `F`.
- `extinction_probability(offspring; generations)` and `end_of_outbreak(offspring, gt, onsets; at)` take an offspring distribution.
- Import the method names, which are not exported; see [count examples](examples-counts.md).

## Gotchas

- Written for `0.1`, not registered when this card was written.
- `gt` can be a continuous generation time, which needs `using CensoredDistributions`, or a vector of daily probabilities.
- `history` is the cases before day 1 and has no default, because leaving it out biases the first estimates upwards.
- Counts by report date give a late reproduction number, and recent days need a nowcast first.
