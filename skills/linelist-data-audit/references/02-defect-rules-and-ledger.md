# Stage 2: Defect Rules, Scaling, and Ledger Design

## Entry Gate

Verify that `data-audit-log.md` contains a completed `## Stage 1` characterisation.
Ask the user which language or tool they want to use before writing any audit or cleaning code.
If the user chooses EpiAware Julia packages for downstream modelling or cross-checks, load the `epiaware-packages` skill (or see [epiaware-packages](https://github.com/EpiAware/skills/tree/main/skills/epiaware-packages)).

## Steps

1. **Define duplicate versus vintage-amendment resolution**.
   Distinguish exact duplicate rows from amended vintage updates sharing a `case_id` ([Badker et al. 2021](https://doi.org/10.1136/bmjgh-2021-005542)).
   Collapse exact duplicates first, then retain the latest valid `vintage_date` per `case_id` while recording superseded vintage rows in the cleaning ledger.
   Never drop all rows for a duplicated `case_id`, and never keep an older preliminary vintage over a later amendment.
2. **Specify biological date-ordering rules**.
   Flag biologically impossible orderings such as symptom onset after death, hospital admission after death, or report before onset when reporting requires onset.
   Keep biologically plausible negative delays separate, such as negative serial intervals under presymptomatic transmission ([Charniga et al. 2024](https://doi.org/10.1371/journal.pcbi.1012520)).
   Never silently delete flagged records; preserve them in a quarantine or flag column with an explicit justification.
3. **Normalise timestamps and test for date heaping**.
   Convert mixed ISO dates and timezone-offset timestamps to UTC before deriving calendar dates so midnight crossings do not create spurious negative delays.
   Record weekday frequencies and digit preference (such as Monday or 1st and 15th heaping) via a uniform chi-squared check.
4. **Separate three missingness and truncation regimes**.
   Follow the three-way distinction in [chronodist](https://github.com/seabbs/chronodist):
   - **(a) Erroneous or swapped dates**: recorded dates violate biological or pipeline ordering.
   - **(b) Genuinely missing dates**: the event occurred but its date was unrecorded.
   - **(c) Right-truncated events**: the event has not yet occurred by the observation cutoff.
   Never lump (b) and (c) into one missing category, and never apply silent complete-case filtering without testing missingness against delay length and severity.
5. **Check algorithmic scaling and lock Stage 3 fixtures**.
   Confirm deduplication scales as $O(N \log N)$ and rule validation scales as $O(N)$ across $N$ records and $S$ strata without quadratic self-joins.
   Do not run raw wall-clock micro-benchmarks.
   Lock applicable canonical fixtures from `assets/fixtures/README.md`: `L1` (mandatory), `L2` (mixed precision, time zones, heaping, or sharing), and `L3` (missing dates near an active cutoff).

## Exit Gate

Append `## Stage 2` to `data-audit-log.md` with explicit rule definitions, ledger categories, scaling check, script path, and locked Stage 3 fixture list.
Proceed to [03-verify-canonical.md](03-verify-canonical.md).
