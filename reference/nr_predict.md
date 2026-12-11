# Assumed probability of not responding to the next wave

Runs the prior score
([`nr_score_prior()`](https://pmpk20.github.io/nonResponder/reference/nr_score_prior.md))
and the break-off transfer score
([`nr_score_breakoff()`](https://pmpk20.github.io/nonResponder/reference/nr_score_breakoff.md)),
mean-matches each to the assumed rate
([`nr_calibrate()`](https://pmpk20.github.io/nonResponder/reference/nr_calibrate.md)),
and mixes them: `p = mix * p_A + (1 - mix) * p_B`. The mix is a
heuristic with no evidence that it beats either component; its ranks can
change with the rate. When the break-off score cannot be computed, the
output is the prior score alone and `Score_Basis` says why.

## Usage

``` r
nr_predict(
  w,
  rate,
  rate_source = NULL,
  outcome = "no_complete",
  mix = 0.5,
  weights = nonResponder::nr_weights
)
```

## Arguments

- w:

  An `nr_wave` after
  [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
  (and optionally
  [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)).

- rate:

  Required: an `nr_rate` (e.g. from
  [`nr_benchmark()`](https://pmpk20.github.io/nonResponder/reference/nr_benchmark.md))
  or a number with `rate_source`.

- rate_source:

  Required when `rate` is a number.

- outcome:

  `"no_complete"` or `"no_record"`.

- mix:

  Weight of the break-off score in the mix, 0 to 1.

- weights:

  Weight table, default
  [nr_weights](https://pmpk20.github.io/nonResponder/reference/nr_weights.md).

## Value

An `nr_prediction`: `table` (one row per completer to be scored, ranked)
plus the score objects, rate and settings.

## Details

Without next-wave outcomes these are assumed probabilities to plan
fieldwork, not validated predictions; score them with
[`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md)
once the next wave arrives. `Probability_At_Rate_Low` and `_High` are
rate scenarios at the ends of the benchmark range: they show dependence
on the level only, not uncertainty in weights, transfer or model form.

## Examples

``` r
f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
w <- nr_status(nr_read_qualtrics(f, id = "ID"), consent = "Consent")
#> Status: complete 2166, breakoff 834, preview 15.
w <- nr_map(w, age = "Age", panel = "Panel", device = "Device",
  mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0),
                  unmatched = "missing", scores = "prior"),
  blocks = list(B1 = c("B1_Q1", "B1_Q2"), B2 = c("Age", "Gender", "Education"),
                B3 = c("B3_Q1", "B3_Q2"), B4 = c("B4_Q1", "B4_Q2"),
                B5 = c("B5_Q1", "Further", "Comment")))
#> Auto-mapped Qualtrics fields: log_duration (Duration (in seconds)),
#> start_hour_band (StartDate), and weekend (StartDate).
#> ℹ Map a predictor yourself to override, or set `auto = FALSE`.
#> Warning: Screen-outs are unknown: Qualtrics records a response the survey flow ended
#> early as finished, so any screen-outs are counted as complete.
#> ℹ Run `nr_add_burden()` with the survey's QSF before `nr_map()`, give
#>   `nr_status(screen_out = )` a column, or `screen_out = FALSE` if the survey
#>   has no screen-outs.
#> Matched 3 of 22 weighted predictors, carrying 27% of the total absolute
#> reference weight.
#> No mapped predictor with a non-null weight in: Commitment.
pr <- nr_predict(w, rate = nr_benchmark("opt_in_multi", gap_months = 6))
head(pr$table)
#> # A tibble: 6 × 20
#>   ID     Response_Id      Panel Probability_Of_Not_Resp…¹ Rank_1_Is_Most_Likel…²
#>   <chr>  <chr>            <chr>                     <dbl>                  <int>
#> 1 S02357 R_P0000000002357 C                         0.388                      1
#> 2 S02549 R_P0000000002549 C                         0.388                      1
#> 3 S01890 R_P0000000001890 C                         0.390                      3
#> 4 S00170 R_P0000000000170 C                         0.393                      4
#> 5 S00585 R_P0000000000585 C                         0.393                      5
#> 6 S00405 R_P0000000000405 C                         0.396                      6
#> # ℹ abbreviated names: ¹​Probability_Of_Not_Responding_Next_Wave,
#> #   ²​Rank_1_Is_Most_Likely_To_Respond
#> # ℹ 15 more variables: Percentile <dbl>, Probability_Prior <dbl>,
#> #   Probability_Breakoff_Transfer <dbl>,
#> #   Rank_Difference_Prior_Vs_Breakoff <int>, Probability_At_Rate_Low <dbl>,
#> #   Probability_At_Rate_High <dbl>, Contribution_Demographic <dbl>,
#> #   Contribution_Paradata <dbl>, Contribution_Commitment <dbl>, …
```
