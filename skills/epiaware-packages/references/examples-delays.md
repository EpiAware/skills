# Examples: Delays, Pathways, and Generation Times

Each example runs on its own unless it says otherwise.
They were run on the versions named in the cards, most of which were not released when this page was written.
If a name is missing, check the installed version against the card before changing the code.

## Estimate a Reporting Delay

The data are made up, with a true `LogNormal(1.4, 0.5)`.
Swap `rows` for one row per person, and keep the shape of `loglik`.

```julia
using CensoredDistributions, Distributions, DistributionsInference
using Bijectors, Optim
using DistributionsInference: from_inference, to_logdensity, to_unconstrained
import LogDensityProblems as LDP, Random

# One row per person: the delay in whole days, and the days from the first event
# to the cut-off date.
Random.seed!(1)
rows = NamedTuple{(:delay, :follow_up), Tuple{Int, Int}}[]
while length(rows) < 300
    follow_up = rand(1:20)
    delay = floor(Int, rand() + rand(LogNormal(1.4, 0.5)))
    delay < follow_up && push!(rows, (; delay, follow_up))
end

# Both dates are known to the day, and delays past the cut-off are not in the data.
function loglik(d, rows)
    seen = double_interval_censored(
        d, Uniform(0, 1); upper = [r.follow_up for r in rows], interval = 1
    )
    return logpdf(seen, [r.delay for r in rows])
end

problem = to_logdensity(LogNormal(1.0, 1.0), rows; loglik, unconstrained = true)
best = optimize(
    z -> -LDP.logdensity(problem, z), to_unconstrained(problem), LBFGS()
)
fitted = from_inference(problem, Optim.minimizer(best))
```

## Sample It Instead

`Wren` draws from the posterior, and `from_inference` turns the draws back into distributions.
`DistributionsInference` `0.2` works with `Wren` `0.2`.

```julia
using DistributionsInference, Distributions, Wren, ForwardDiff, Random
using DistributionsInference: from_inference, to_wren
using Statistics: mean

delays = rand(Xoshiro(1), Gamma(3.0, 1.5), 200)
template = with_priors(
    Gamma(2.0, 1.0);
    priors = Dict(:alpha => LogNormal(1.0, 0.5), :theta => LogNormal(0.0, 0.5))
)
model = to_wren(template, delays)
chain = Wren.nuts(
    Xoshiro(1), model, 500, 1;
    adtype = Wren.AutoForwardDiff(), progress = false
)
from_inference(template, chain, mean)           # one fitted Gamma
from_inference(template, chain; each = true)    # one for each draw
```

To score censored dates, pass the `loglik` above to `to_wren` too.
For Turing, use `to_turing(template, delays)` with `using Turing`, and `sample(model, NUTS(), 500)`.

## Score a Pathway with Two Outcomes

```julia
using ComposedDistributions, Distributions

pathway = sequential(
    :onset_admit => LogNormal(1.2, 0.6),
    :admit_out => resolve(
        :death => (Gamma(3.0, 3.0), 0.3), :recover => Gamma(4.0, 2.0)
    ),
)
event_names(pathway)    # (:onset, :admit, :death, :recover)

# Whole-day dates, a cut-off on day 40, and an outcome not seen by then.
person = (
    onset = 30.0, admit = 33.0, death = missing, recover = missing,
    interval = 1.0, obs_time = 40.0,
)
logpdf(pathway, person)
```

## Find a Generation Time or Serial Interval

```julia
using ComposedDistributions, Distributions
using GenerationTime, LoweredDistributions

# From the stages of an SEIR model: latent, then infectious at a constant rate.
stages = lower(
    sequential(:latent => Gamma(2.0, 1.5), :infectious => Exponential(3.0))
)
gt = generation_time(stages, [0.0, 0.0, 1.0])
mean(gt)    # 6 days

# The serial interval it implies. It can be negative.
si = serial_interval(Gamma(2.5, 2.0), LogNormal(1.6, 0.5))
cdf(si, 0.0)
```
