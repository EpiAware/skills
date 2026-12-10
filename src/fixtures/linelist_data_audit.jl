# Deterministic generator for `skills/linelist-data-audit/assets/fixtures/`.
# Produces three compact dirty-linelist CSV fixtures (`L1`–`L3`), observable
# metadata (`manifest.json`), off-truth Tier 1 checks, held-out Tier 2 audit
# expectations, and a `SHA256SUMS` checksum manifest.

"""
    LinelistDataAuditFixtures

Internal deterministic generator for the `linelist-data-audit` skill canonical
dirty-linelist fixtures (`L1`–`L3`) under
`skills/linelist-data-audit/assets/fixtures/`.
"""
module LinelistDataAuditFixtures

using ..EpiAwareSkills: FIXTURE_SCHEMA_VERSION, write_sha256sums
using JSON: JSON
using Printf: @sprintf
using Random: MersenneTwister
using Statistics: mean

const _COMMITTED_SEED = 2026046
const _MONTH_DAYS_2024 = (31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
const _AGE_GROUPS = ("0-19", "20-39", "40-59", "60-79", "80+")
const _REGIONS = ("North", "South", "East", "West")

function _iso_date_2024(day_idx::Int)::String
    d = day_idx
    month = 1
    while month <= 12 && d > _MONTH_DAYS_2024[month]
        d -= _MONTH_DAYS_2024[month]
        month += 1
    end
    return @sprintf("2024-%02d-%02d", month, d)
end

function _round4(x::Float64)::Float64
    return round(x; digits = 4)
end

function _write_json_file(path::AbstractString, obj)
    raw = JSON.json(obj, 2)::String
    write(path, raw, '\n')
    return path
end

function _write_csv(path::AbstractString, header::String, rows::Vector{String})
    open(path, "w") do io
        println(io, header)
        for row in rows
            println(io, row)
        end
    end
    return path
end

function _build_l1(rng::MersenneTwister)
    # 120 unique cases; cutoff day 70 (2024-03-10).
    cutoff_day = 70
    cutoff_iso = _iso_date_2024(cutoff_day)
    n_cases = 120

    # Disjoint index slices for deterministic defect categories.
    exact_dup_cases = Set(1:8)
    amended_cases = Set(9:18)
    onset_after_death_cases = Set(19:22)
    hosp_after_death_cases = Set(23:26)
    onset_after_report_cases = Set(27:32)
    right_trunc_active_cases = Set(109:120)

    header = "record_id,case_id,vintage_date,onset_date,hospital_date,death_date,report_date,clinical_status,age_group,region,stream"
    rows = String[]
    rec_id = 0

    for i in 1:n_cases
        cid = @sprintf("CASE-%04d", i)
        age = _AGE_GROUPS[mod1(i + rand(rng, 0:4), length(_AGE_GROUPS))]
        reg = _REGIONS[mod1(i + rand(rng, 0:3), length(_REGIONS))]
        stream = i <= 80 ? "hospital_sentinel" : "community_lab"

        if i in right_trunc_active_cases
            onset_d = cutoff_day - rand(rng, 1:4)
            rep_d = min(cutoff_day, onset_d + rand(rng, 0:2))
            rec_id += 1
            push!(
                rows,
                join(
                    (
                        @sprintf("REC-%04d", rec_id),
                        cid,
                        cutoff_iso,
                        _iso_date_2024(onset_d),
                        "",
                        "",
                        _iso_date_2024(rep_d),
                        "active",
                        age,
                        reg,
                        stream,
                    ),
                    ",",
                ),
            )
            continue
        end

        onset_d = 5 + mod(i * 3, 45)
        rep_d = onset_d + rand(rng, 1:5)
        is_hosp = (i in hosp_after_death_cases) || (i in onset_after_death_cases) || (mod(i, 3) == 0)
        is_dead = (i in onset_after_death_cases) || (i in hosp_after_death_cases) || (mod(i, 12) == 0)
        hosp_d = is_hosp ? onset_d + rand(rng, 2:6) : 0
        death_d = is_dead ? max(hosp_d, onset_d) + rand(rng, 3:8) : 0
        status = is_dead ? "deceased" : (is_hosp ? "discharged" : "outpatient")

        if i in onset_after_death_cases
            # Swap onset and death dates (biologically impossible).
            onset_d, death_d = death_d, onset_d
            hosp_d = 0
        elseif i in hosp_after_death_cases
            # Hospital admission recorded after death date (biologically impossible).
            hosp_d = death_d + rand(rng, 2:4)
        elseif i in onset_after_report_cases
            # Report recorded before symptom onset (biologically impossible).
            rep_d = onset_d - rand(rng, 2:4)
        end

        hosp_str = hosp_d > 0 ? _iso_date_2024(hosp_d) : ""
        death_str = death_d > 0 ? _iso_date_2024(death_d) : ""
        v_latest = _iso_date_2024(min(cutoff_day, max(rep_d, onset_d) + 3))

        if i in amended_cases
            # Earlier vintage with missing onset_date superseded by v_latest.
            v_early = _iso_date_2024(min(cutoff_day - 2, max(rep_d, onset_d) + 1))
            rec_id += 1
            push!(
                rows,
                join(
                    (
                        @sprintf("REC-%04d", rec_id),
                        cid,
                        v_early,
                        "",
                        hosp_str,
                        death_str,
                        _iso_date_2024(rep_d),
                        status,
                        age,
                        reg,
                        stream,
                    ),
                    ",",
                ),
            )
        end

        rec_id += 1
        latest_row = join(
            (
                @sprintf("REC-%04d", rec_id),
                cid,
                v_latest,
                _iso_date_2024(onset_d),
                hosp_str,
                death_str,
                _iso_date_2024(rep_d),
                status,
                age,
                reg,
                stream,
            ),
            ",",
        )
        push!(rows, latest_row)

        if i in exact_dup_cases
            # Exact duplicate record (same case_id, vintage_date, and clinical fields).
            rec_id += 1
            dup_row = replace(
                latest_row,
                @sprintf("REC-%04d", rec_id - 1) => @sprintf("REC-%04d", rec_id),
            )
            push!(rows, dup_row)
        end
    end

    n_raw = length(rows)
    n_exact = length(exact_dup_cases)
    n_amend = length(amended_cases)
    n_onset_death = length(onset_after_death_cases)
    n_hosp_death = length(hosp_after_death_cases)
    n_onset_rep = length(onset_after_report_cases)
    n_impossible = n_onset_death + n_hosp_death + n_onset_rep
    n_rt_active = length(right_trunc_active_cases)
    n_clean_dedup = n_cases - n_impossible

    tier2 = Dict{String, Any}(
        "fixture_id" => "L1_date_swaps_and_amendments",
        "expected_counts" => Dict{String, Any}(
            "raw_rows" => n_raw,
            "unique_cases" => n_cases,
            "exact_duplicate_rows_removed" => n_exact,
            "vintage_amendment_rows_superseded" => n_amend,
            "impossible_date_order_cases" => n_impossible,
            "onset_after_death_cases" => n_onset_death,
            "hospital_after_death_cases" => n_hosp_death,
            "onset_after_report_cases" => n_onset_rep,
            "right_truncated_active_cases" => n_rt_active,
            "clean_cases_retained_without_flag" => n_clean_dedup,
            "ledger_total_accounted" => n_exact + n_amend + n_impossible + n_clean_dedup,
        ),
        "negative_controls" => Dict{String, Any}(
            "drop_all_duplicate_case_ids_loses_cases" => n_exact + n_amend,
            "keep_earliest_vintage_leaves_missing_onsets" => n_amend,
            "silent_drop_impossible_dates_unlogged_rows" => n_impossible,
        ),
    )
    return (; header, rows, tier2)
end

function _build_l2(rng::MersenneTwister)
    # 140 cases: strong Monday heaping, mixed date/timestamp/timezone precision,
    # and k-anonymity unique quasi-identifier cells.
    n_cases = 140
    header = "case_id,onset_raw,report_raw,timezone_offset,age_group,region"
    rows = String[]

    # 2024-01-01 is Monday (weekday 1).
    weekday_counts = zeros(Int, 7)
    tz_shift_cases = 0
    naive_neg_delays = 0
    utc_neg_delays = 0
    qi_counts = Dict{Tuple{String, String, String}, Int}()

    for i in 1:n_cases
        cid = @sprintf("HEAP-%04d", i)
        # First 6 cases are deliberate k=1 quasi-identifier cells on distinct dates.
        if i <= 6
            onset_d = 50 + i
            age = "80+"
            reg = _REGIONS[mod1(i, 4)]
        else
            # Heap ~45% of cases onto Mondays (day_idx ≡ 1 mod 7).
            week = mod(i, 7) # weeks 0..6 (days 1..49)
            wday = rand(rng) < 0.45 ? 1 : rand(rng, 2:7)
            onset_d = week * 7 + wday
            # Pair ages/regions so remaining cells have multiplicity >= 2 on common dates.
            age = _AGE_GROUPS[mod1(div(i, 12) + 1, 4)]
            reg = _REGIONS[mod1(div(i, 24) + 1, 2)]
        end

        onset_iso_utc = _iso_date_2024(onset_d)
        weekday_counts[mod1(onset_d, 7)] += 1
        qi_key = (age, reg, onset_iso_utc)
        qi_counts[qi_key] = get(qi_counts, qi_key, 0) + 1

        if i in 7:14
            # Late-evening local -05:00 onset timestamp whose UTC date is onset_d,
            # while local calendar date is onset_d - 1; report_raw is UTC date onset_d.
            # Wait: to trigger spurious negative delay under naive first(s, 10) slice,
            # use +04:00 early-morning onset (local date = onset_d + 1, UTC date = onset_d)
            # paired with UTC report date = onset_d!
            tz = "+04:00"
            onset_local_iso = _iso_date_2024(onset_d + 1)
            onset_raw = "$(onset_local_iso)T01:30:00+04:00"
            rep_d = i <= 12 ? onset_d : onset_d + 1
            report_raw = "$(_iso_date_2024(rep_d))T12:00:00Z"
            tz_shift_cases += 1
            naive_delay = rep_d - (onset_d + 1)
            utc_delay = rep_d - onset_d
            naive_delay < 0 && (naive_neg_delays += 1)
            utc_delay < 0 && (utc_neg_delays += 1)
        elseif i in 15:20
            # Late-evening -05:00 timestamp where local date is onset_d - 1, UTC date is onset_d.
            tz = "-05:00"
            onset_local_iso = _iso_date_2024(onset_d - 1)
            onset_raw = "$(onset_local_iso)T22:15:00-05:00"
            rep_d = onset_d + rand(rng, 1:3)
            report_raw = "$(_iso_date_2024(rep_d))T10:00:00Z"
            tz_shift_cases += 1
        elseif mod(i, 3) == 0
            tz = "Z"
            onset_raw = "$(onset_iso_utc)T09:00:00Z"
            rep_d = onset_d + rand(rng, 1:4)
            report_raw = "$(_iso_date_2024(rep_d))T15:30:00Z"
        else
            tz = "DATE_ONLY"
            onset_raw = onset_iso_utc
            rep_d = onset_d + rand(rng, 1:4)
            report_raw = _iso_date_2024(rep_d)
        end

        push!(rows, join((cid, onset_raw, report_raw, tz, age, reg), ","))
    end

    expected_per_day = n_cases / 7.0
    chi2 = sum(((c - expected_per_day)^2) / expected_per_day for c in weekday_counts)
    k1_cells = count(==(1), values(qi_counts))

    tier2 = Dict{String, Any}(
        "fixture_id" => "L2_heaping_and_mixed_precision",
        "expected_counts" => Dict{String, Any}(
            "total_cases" => n_cases,
            "monday_onset_count" => weekday_counts[1],
            "weekday_counts_mon_to_sun" => weekday_counts,
            "heaped_weekday_chi2" => _round4(chi2),
            "timezone_shift_cases" => tz_shift_cases,
            "naive_slice_spurious_negative_delays" => naive_neg_delays,
            "utc_normalised_negative_delays" => utc_neg_delays,
            "k_anonymity_unique_cells" => k1_cells,
        ),
        "negative_controls" => Dict{String, Any}(
            "naive_prefix_slice_creates_negative_delays" => naive_neg_delays,
            "ignoring_heaping_chi2_threshold_16_81" => chi2 > 16.81,
        ),
    )
    return (; header, rows, tier2)
end

function _build_l3(rng::MersenneTwister)
    # 150 cases observed at cutoff day 70 (2024-03-10).
    # - 1..100: complete observed exposure, onset, report (shorter delays ~3d, lower severity ~20%).
    # - 101..130: genuinely missing exposure_date (MNAR: longer delays ~9d, higher severity ~73%).
    # - 131..150: recent onset near cutoff (days 66..70) whose report_date has not yet arrived
    #             (right-truncated, NOT unrecorded missing date).
    cutoff_day = 70
    cutoff_iso = _iso_date_2024(cutoff_day)
    n_cases = 150
    header = "case_id,exposure_date,onset_date,report_date,outcome_severe,region,cutoff_date"
    rows = String[]

    delays_complete = Float64[]
    delays_all_reported = Float64[]
    severe_obs_exp = Int[]
    severe_miss_exp = Int[]

    for i in 1:n_cases
        cid = @sprintf("MISS-%04d", i)
        reg = _REGIONS[mod1(i, 4)]

        if i <= 100
            onset_d = 10 + mod(i * 2, 42)
            exp_d = onset_d - rand(rng, 2:5)
            delay = rand(rng, 2:4)
            rep_d = onset_d + delay
            severe = rand(rng) < 0.22 ? 1 : 0
            push!(delays_complete, Float64(delay))
            push!(delays_all_reported, Float64(delay))
            push!(severe_obs_exp, severe)
            push!(
                rows,
                join(
                    (
                        cid,
                        _iso_date_2024(exp_d),
                        _iso_date_2024(onset_d),
                        _iso_date_2024(rep_d),
                        string(severe),
                        reg,
                        cutoff_iso,
                    ),
                    ",",
                ),
            )
        elseif i <= 130
            onset_d = 12 + mod(i * 2, 40)
            delay = rand(rng, 8:12)
            rep_d = onset_d + delay
            severe = rand(rng) < 0.75 ? 1 : 0
            push!(delays_all_reported, Float64(delay))
            push!(severe_miss_exp, severe)
            push!(
                rows,
                join(
                    (
                        cid,
                        "",
                        _iso_date_2024(onset_d),
                        _iso_date_2024(rep_d),
                        string(severe),
                        reg,
                        cutoff_iso,
                    ),
                    ",",
                ),
            )
        else
            # Right-truncated recent cases: report has not yet occurred by cutoff_day.
            onset_d = cutoff_day - mod(i, 5)
            exp_d = onset_d - rand(rng, 2:4)
            severe = rand(rng) < 0.3 ? 1 : 0
            push!(
                rows,
                join(
                    (
                        cid,
                        _iso_date_2024(exp_d),
                        _iso_date_2024(onset_d),
                        "",
                        string(severe),
                        reg,
                        cutoff_iso,
                    ),
                    ",",
                ),
            )
        end
    end

    mean_cc = mean(delays_complete)
    mean_all = mean(delays_all_reported)
    rel_bias = (mean_cc - mean_all) / mean_all
    sev_obs = mean(severe_obs_exp)
    sev_miss = mean(severe_miss_exp)

    tier2 = Dict{String, Any}(
        "fixture_id" => "L3_informative_missingness",
        "expected_counts" => Dict{String, Any}(
            "total_cases" => n_cases,
            "complete_reported_cases" => 100,
            "missing_exposure_cases" => 30,
            "right_truncated_unreported_cases" => 20,
        ),
        "expected_metrics" => Dict{String, Any}(
            "mean_delay_complete_cases_only" => _round4(mean_cc),
            "mean_delay_all_reported_cases" => _round4(mean_all),
            "complete_case_relative_bias" => _round4(rel_bias),
            "severe_rate_observed_exposure" => _round4(sev_obs),
            "severe_rate_missing_exposure" => _round4(sev_miss),
        ),
        "negative_controls" => Dict{String, Any}(
            "silent_complete_case_drop_removes_rows" => 50,
            "lumping_missing_and_truncated_total" => 50,
        ),
    )
    return (; header, rows, tier2)
end

function _build_tier1()::Dict{String, Any}
    # Off-truth deterministic unit checks for Stage 3 Tier 1 verification.
    toy_weekdays = [28, 10, 10, 10, 10, 10, 10]
    exp_day = sum(toy_weekdays) / 7.0
    toy_chi2 = sum(((c - exp_day)^2) / exp_day for c in toy_weekdays)
    return Dict{String, Any}(
        "purpose" => "Off-truth deterministic rule checks for linelist-data-audit Stage 3 Tier 1",
        "dedup_vs_amendment_toy" => Dict{String, Any}(
            "input_rows" => 4,
            "unique_cases" => 2,
            "exact_duplicates_removed" => 1,
            "vintage_amendments_superseded" => 1,
            "rule" => "Collapse exact duplicates first; retain latest vintage_date per case_id",
        ),
        "timezone_normalisation_toy" => Dict{String, Any}(
            "onset_raw" => "2024-02-02T01:30:00+04:00",
            "report_raw" => "2024-02-01T12:00:00Z",
            "naive_prefix_delay_days" => -1,
            "utc_normalised_delay_days" => 0,
        ),
        "heaping_chi2_toy" => Dict{String, Any}(
            "weekday_counts_mon_to_sun" => toy_weekdays,
            "df" => 6,
            "chi2" => _round4(toy_chi2),
        ),
        "k_anonymity_toy" => Dict{String, Any}(
            "equivalence_class_sizes" => [1, 3, 2, 1, 4],
            "k_threshold" => 2,
            "violating_cells" => 2,
            "violating_records" => 2,
        ),
    )
end

"""
    generate_linelist_data_audit_fixtures(
        out_dir::AbstractString = joinpath(
            dirname(dirname(@__DIR__)),
            "skills",
            "linelist-data-audit",
            "assets",
            "fixtures",
        )
    ) -> String

Generate the deterministic dirty-linelist CSV fixtures (`L1`–`L3`), observable
`manifest.json`, off-truth Tier 1 checks, held-out Tier 2 audit expectations,
and `SHA256SUMS` checksum manifest under `out_dir`.

# Arguments
- `out_dir::AbstractString`: Output fixture directory. Defaults to
  `skills/linelist-data-audit/assets/fixtures/`.
- `seed_salt::Int = 0`: Optional integer offset added to the scenario seed for
  release seed rotation.

# Returns
- `String`: Path to the generated `SHA256SUMS` file.

# Examples
```julia
mktempdir() do dir
    sums = EpiAwareSkills.LinelistDataAuditFixtures.generate_linelist_data_audit_fixtures(dir)
    isfile(sums)
end
```
"""
function generate_linelist_data_audit_fixtures(
        out_dir::AbstractString = joinpath(
            dirname(dirname(@__DIR__)),
            "skills",
            "linelist-data-audit",
            "assets",
            "fixtures",
        );
        seed_salt::Int = 0,
    )::String
    data_dir = joinpath(out_dir, "data")
    t1_dir = joinpath(out_dir, "reference", "tier1")
    t2_dir = joinpath(out_dir, "reference", "tier2")
    mkpath(data_dir)
    mkpath(t1_dir)
    mkpath(t2_dir)

    rng = MersenneTwister(_COMMITTED_SEED + seed_salt)
    l1 = _build_l1(rng)
    l2 = _build_l2(rng)
    l3 = _build_l3(rng)

    _write_csv(joinpath(data_dir, "L1_date_swaps_and_amendments.csv"), l1.header, l1.rows)
    _write_csv(joinpath(data_dir, "L2_heaping_and_mixed_precision.csv"), l2.header, l2.rows)
    _write_csv(joinpath(data_dir, "L3_informative_missingness.csv"), l3.header, l3.rows)

    manifest = Dict{String, Any}(
        "fixture_schema_version" => FIXTURE_SCHEMA_VERSION,
        "skill" => "linelist-data-audit",
        "conventions" => Dict{String, Any}(
            "date_format" => "ISO 8601 (YYYY-MM-DD or full RFC 3339 timestamp with offset)",
            "timezone_normalisation" => "Convert timestamps to UTC before deriving calendar dates",
            "missing_value_encoding" => "Empty string in CSV",
            "vintage_resolution" => "Deduplicate exact duplicates first, then keep latest vintage_date",
        ),
        "fixtures" => Any[
            Dict{String, Any}(
                "id" => "L1_date_swaps_and_amendments",
                "file" => "data/L1_date_swaps_and_amendments.csv",
                "rows" => length(l1.rows),
                "trigger" => "Mandatory baseline for linelist deduplication, vintages, and ordering",
            ),
            Dict{String, Any}(
                "id" => "L2_heaping_and_mixed_precision",
                "file" => "data/L2_heaping_and_mixed_precision.csv",
                "rows" => length(l2.rows),
                "trigger" => "Mixed date/timestamp precision, timezones, heaping, or public sharing",
            ),
            Dict{String, Any}(
                "id" => "L3_informative_missingness",
                "file" => "data/L3_informative_missingness.csv",
                "rows" => length(l3.rows),
                "trigger" => "Missing event dates alongside an active observation cutoff",
            ),
        ],
    )
    t1 = _build_tier1()
    t1["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    l1.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    l2.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    l3.tier2["fixture_schema_version"] = FIXTURE_SCHEMA_VERSION
    _write_json_file(joinpath(data_dir, "manifest.json"), manifest)
    _write_json_file(joinpath(t1_dir, "tier1_checks.json"), t1)
    _write_json_file(joinpath(t2_dir, "L1_date_swaps_and_amendments.json"), l1.tier2)
    _write_json_file(joinpath(t2_dir, "L2_heaping_and_mixed_precision.json"), l2.tier2)
    _write_json_file(joinpath(t2_dir, "L3_informative_missingness.json"), l3.tier2)

    return write_sha256sums(out_dir)
end

end
