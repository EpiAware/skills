# Surveillance Data Defects and Common Pitfalls

Concrete failure modes that distort downstream delay, nowcasting, and $R_t$ analyses when left unaudited before modelling.

## 1. Duplicate IDs Versus Amended Vintage Updates
- Surveillance extracts frequently contain both exact duplicate rows and later amended vintages for the same `case_id` ([Badker et al. 2021](https://doi.org/10.1136/bmjgh-2021-005542)).

- Dropping every row with a repeated `case_id` discards real cases, while keeping the earliest row discards updated onset or outcome dates.

- Collapse exact duplicates first, then retain the latest valid `vintage_date` per `case_id` and record every superseded row in the cleaning ledger (`L1` negative control).

## 2. Biologically Impossible Dates Versus Plausible Negative Delays
- Symptom onset after death, hospital admission after death, or report before onset when reporting follows onset indicate date-entry errors or column swaps (`L1`).

- By contrast, negative serial intervals can occur genuinely under presymptomatic transmission and must never be clamped or dropped as errors ([Charniga et al. 2024](https://doi.org/10.1371/journal.pcbi.1012520)).

- Flag impossible orderings explicitly in a quarantine column instead of silently deleting rows.

## 3. Timezone Truncation and Weekly Date Heaping
- Slicing the first 10 characters (`YYYY-MM-DD`) of mixed timezone timestamps without converting to UTC shifts midnight-crossing dates by a full day and manufactures spurious negative delays (`L2` negative control).

- Recall bias and batch reporting heap dates onto Mondays or the 1st and 15th of the month, inflating variance and breaking integer-day delay assumptions.

- Test weekday uniformity with a chi-squared diagnostic and document heaping before downstream modelling.

## 4. Conflating Missing Dates, Erroneous Dates, and Right Truncation
- Real-time linelists contain three distinct anomalies: (a) erroneous or swapped dates, (b) genuinely missing dates where the event occurred unrecorded, and (c) right-truncated events that have not yet occurred by cutoff ([chronodist](https://github.com/seabbs/chronodist)).

- Lumping (b) and (c) together destroys truncation conditioning in `delay-distribution` and `nowcasting`.

- Silent complete-case filtering when missingness correlates with longer reporting delays or severe outcomes severely biases delay estimates downward (`L3` negative control).

## 5. Stream Mixing and Re-Identification Risk
- Pooling heterogeneous surveillance streams (such as hospital sentinel and community laboratory feeds) without recording stream indicators confounds ascertainment shifts with transmission changes ([Sherratt et al. 2021](https://doi.org/10.1098/rstb.2020.0283)).

- Even after removing names and IDs, rare combinations of `age_group`, `region`, and exact event date can leave $k = 1$ unique individuals re-identifiable upon publication (`L2`).

- Check $k$-anonymity equivalence classes and document any date coarsening or suppression before release ([Charniga et al. 2024](https://doi.org/10.1371/journal.pcbi.1012520)).
