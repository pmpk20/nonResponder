# Literature-weighted prior score (score B)

For each completer to be scored: continuous predictors winsorised at the
1st and 99th percentiles, missing values set to the sample mean, every
predictor standardised over the completers. Each predictor's weight per
SD is computed in this sample: the natural-unit effect in
[nr_weights](https://pmpk20.github.io/nonResponder/reference/nr_weights.md)
times the predictor's SD (rows already "per SD" are used as they are),
so a per-year effect stays a per-year effect. Direction-only rows get
the unit weight U (the median absolute per-SD weight of the effect rows
used) with the published sign: a convention, not an estimate. Null rows
get 0. Zero-variance predictors are dropped with a message. Panel has no
published weight, so compare this score within panel.

## Usage

``` r
nr_score_prior(w, outcome = "no_complete", weights = nonResponder::nr_weights)
```

## Arguments

- w:

  An `nr_wave` after
  [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md).

- outcome:

  `"no_complete"` or `"no_record"`.

- weights:

  Weight table, default
  [nr_weights](https://pmpk20.github.io/nonResponder/reference/nr_weights.md).

## Value

An `nr_score_prior` object: `eta` (centred linear index, log-odds),
`ids`, `families` (sub-scores that add up to `eta`), `terms`,
`unit_weight`, `dropped`, and `z` (the standardised predictors, one
column per term, rows as `ids`; used by
[`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md)
and
[`nr_update()`](https://pmpk20.github.io/nonResponder/reference/nr_update.md)).

## Examples

``` r
f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
w <- nr_status(nr_read_qualtrics(f, id = "ID"), consent = "Consent")
#> Status: complete 2166, breakoff 834, preview 15.
w <- nr_map(w, age = "Age", mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0),
                                           unmatched = "missing"))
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
s <- nr_score_prior(w)
s$terms
#> # A tibble: 3 × 12
#>   Predictor    Family  Evidence   Effect Effect_Unit   Mean     Sd Weight_Per_SD
#>   <chr>        <chr>   <chr>       <dbl> <chr>        <dbl>  <dbl>         <dbl>
#> 1 age          Demogr… effect   -0.00574 per year    52.4   19.6          -0.112
#> 2 mobile       Parada… effect    0.462   per catego…  0.474  0.499         0.231
#> 3 log_duration Parada… null      0       per SD       6.79   0.394         0    
#> # ℹ 4 more variables: Beta_Per_Unit <dbl>, Winsor_Low <dbl>, Winsor_High <dbl>,
#> #   Citation <chr>
```
