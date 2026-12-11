# Break-off transfer score (score A)

Experimental. Fits a discrete-time logit hazard of break-off over the
periods at risk of all consented starters, then gives each completer to
be scored a probability of breaking off over the expected path. It
assumes that what predicts leaving this wave also predicts not returning
for the next. That may fail: the two have different mechanisms,
completers are the survivors of the trait being modelled, and panel
effects may not carry over or may reverse.

## Usage

``` r
nr_score_breakoff(w, min_events_per_parameter = 10, min_level_events = 10)
```

## Arguments

- w:

  An `nr_wave` after
  [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md).

- min_events_per_parameter:

  Events per parameter below which terms are dropped.

- min_level_events:

  Events below which an indicator column is pooled with the reference;
  also the fewest break-offs needed to fit at all.

## Value

An `nr_score_breakoff` object with `status` `"ok"` or `"fallback"` (and
`reason`).

## Details

**Periods.** With
[`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md):
the QSF blocks each respondent was routed into and shown, and burden so
far (points shown in earlier blocks, per 60 points) enters the model.
Otherwise the ordered block map given to
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md):
a break-off's exit is the block of their last answered column, checked
against `Progress`. Without either, the score is not computed and the
reason is recorded. Export column order is never used as survey order. A
starter with no surveyBurden period, or a mapped position that is not a
period, also gives the fallback (with a warning) rather than an error.

**Leakage rule.** Entry predictors enter every period. A predictor
measured in a block enters only the periods after it. Completion-only
predictors, and predictors with no position, never enter.

**Complexity control.** Periods with no events (or no survivors) are
pooled with the previous period. Indicator columns (binary predictors,
category levels, missing indicators) with fewer than `min_level_events`
events at either value (1 or 0, among those at risk) are pooled with the
reference. While events per parameter are below
`min_events_per_parameter`, terms are dropped: block-measured predictors
(demographics) first, then entry paradata, last mapped first; `panel` is
kept. Non-convergence or separation (a person coefficient above 10 in
absolute value, or fitted probabilities of 0 or 1) gives a fallback with
the reason.

**Person score.** `P_i = 1 - prod_k (1 - h_ik)^w_k`, where `w_k` is the
share of the completers to be scored who were at risk in period `k`, and
burden so far is set to those completers' median. The ranking therefore
depends on person terms only.

## Examples

``` r
f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
w <- nr_status(nr_read_qualtrics(f, id = "ID"), consent = "Consent")
#> Status: complete 2166, breakoff 834, preview 15.
w <- nr_map(w, age = "Age", device = "Device", panel = "Panel",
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
s <- nr_score_breakoff(w)
s$coefficients
#> # A tibble: 14 × 5
#>    Term                    Estimate Std_Error Enters_After_Period Aliased
#>    <chr>                      <dbl>     <dbl>               <dbl> <lgl>  
#>  1 Period group 1         -2.33       0.109                    NA FALSE  
#>  2 Period group 2         -2.44       0.113                    NA FALSE  
#>  3 Period group 3         -1.75       0.174                    NA FALSE  
#>  4 Period group 4         -1.80       0.177                    NA FALSE  
#>  5 Period group 5         -2.01       0.185                    NA FALSE  
#>  6 age                    -0.0199     0.00279                   2 FALSE  
#>  7 device: desktop        -0.567      0.0757                    0 FALSE  
#>  8 device: tablet         -0.751      0.197                     0 FALSE  
#>  9 panel: B                0.366      0.0794                    0 FALSE  
#> 10 panel: C               -0.249      0.106                     0 FALSE  
#> 11 start_hour_band: 00-05  0.188      0.103                     0 FALSE  
#> 12 start_hour_band: 06-11  0.194      0.103                     0 FALSE  
#> 13 start_hour_band: 18-23 -0.000136   0.107                     0 FALSE  
#> 14 weekend                 0.0580     0.0794                    0 FALSE  
```
