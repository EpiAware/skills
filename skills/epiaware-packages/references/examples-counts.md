# Examples: Counts, Reproduction Numbers, and Forecasts

Each example runs on its own unless it says otherwise.
They were run on the versions named in the cards, most of which were not released when this page was written.
If a name is missing, check the installed version against the card before changing the code.
The first three examples share `gt`, `cases`, and `reporting`, so run them in order.

## Estimate a Reproduction Number

```julia
using ReproductionNumber, CensoredDistributions, Distributions
using ReproductionNumber: GrowthRate, Incidence, Instantaneous

gt = Gamma(2.5, 2.0)
reproduction_number(GrowthRate(gt), 0.1)    # R from growth of 0.1 a day
growth_rate(GrowthRate(gt), 1.5)            # and back

# `history` is the cases before day 1, and has no default.
history = fill(20.0, 30)
Rt = [fill(1.5, 25); fill(0.8, 25)]
cases = reproduction_number(Incidence(gt), Rt; history)
estimate = reproduction_number(Instantaneous(gt; window = 7), cases; history)
quantile.(estimate[end], (0.05, 0.5, 0.95))
```

`cases` must be by infection date, or shifted to it, and complete for recent days.
Otherwise the estimate runs late, or drops at the end.

## Spread Infections over a Reporting Delay

```julia
using ComposableRecurrences
using ComposableRecurrences: delay_lags

delay = LogNormal(1.2, 0.5)
reporting = Convolution(delay; lags = delay_lags(delay))
expected = reporting(cases)    # reports each day
```

## Nowcast with a Known Delay

This assumes that the delay does not change and that every case is reported in the end.

```julia
# Counts so far for each day, and the share expected to be reported by now.
so_far = [fill(100, 40); [99, 98, 94, 83, 62, 33, 9, 1]]
share = reporting'(ones(length(so_far)))

# With a Gamma prior on each day's level, the reports still to come are negative
# binomial.
prior = Gamma(1.0, 100.0)
to_come = NegativeBinomial.(
    shape(prior) .+ so_far, (rate(prior) .+ share) ./ (rate(prior) + 1)
)
nowcast = so_far .+ quantile.(to_come, [0.05 0.5 0.95])
```

Check it on past dates before use.
Counts that vary more than a Poisson allows, or a delay that is estimated, need wider intervals.

## Forecast and Score

```julia
using ComposableTimeSeries
using ComposableTimeSeries: forecast, simulate
using ScoringRules: crps

model = ARIMA(1, 1, 0)
values = (θ = Float64[], σ = 0.1, φ = [0.5])
y = simulate(model, values, randn(60))

# 500 possible paths for the next 14 days.
paths = [forecast(model(values), y, randn(14)) for _ in 1:500]
crps([path[14] for path in paths], y[end])
```

Here the score uses the last value seen, to show the call.
Score a real forecast against the count that arrives later.
