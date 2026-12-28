# `GenerationTime.jl`

<!-- generated:start -->
Generation time and serial interval distributions for infectious disease modelling, built from Distributions.jl objects.

- Docs: `https://generationtime.epiaware.org/dev/` (`llms.txt` when published).
- GitHub: `https://github.com/EpiAware/GenerationTime.jl` (MIT licence).
- Registered version: none yet, so this describes `main`; check yours with `Pkg.status("GenerationTime")`, and look names up with `@doc` and `names(GenerationTime)`.
- Extensions load with `using LoweredDistributions` or `using ReproductionNumber`.
<!-- generated:end -->

## When to Use It

For moving between the generation time, the serial interval, and the stages of an illness.
Use `CensoredDistributions.jl` for dates known to the day and `ReproductionNumber.jl` for what the generation time is then used for.

- `serial_interval(gt, incubation)` is the time between onsets implied by a generation time; it can be negative.
- `generation_time(stages, infectiousness)` works from the stages of a compartmental model, with one infectiousness for each stage.
- `GenerationTime.backward` gives what pairs show when counted back from recent cases, and `GenerationTime.realised` what happens as susceptible people run out.
- To fit intervals from transmission pairs, use `CensoredDistributions.jl`.
- See [delay examples](examples-delays.md) and the [tutorials](https://generationtime.epiaware.org/dev/tutorials/).

## Gotchas

- Written for `0.1`.
- A renewal model needs the generation time; a serial interval in its place has the wrong spread and can be negative.
- Pairs seen while cases grow show short intervals, so correct for growth before using the fit.
- Compartmental stages need `using LoweredDistributions`, and infections that enter several stages need `using ReproductionNumber`.
