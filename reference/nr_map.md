# Map export columns to predictors

Codes each named predictor through its recipe
([nr_recipes](https://pmpk20.github.io/nonResponder/reference/nr_recipes.md))
and the
[`nr_col()`](https://pmpk20.github.io/nonResponder/reference/nr_col.md)
settings, records where it was measured, and builds the `persons` table:
one row per consented starter (completes and break-offs), with
`Score = TRUE` for the completers to be predicted. Names that are in
[nr_weights](https://pmpk20.github.io/nonResponder/reference/nr_weights.md)
can enter the prior score; any other name needs a `type` and enters the
break-off score only.

## Usage

``` r
nr_map(
  w,
  ...,
  blocks = NULL,
  qsf = NULL,
  auto = TRUE,
  recipes = nonResponder::nr_recipes,
  weights = nonResponder::nr_weights
)
```

## Arguments

- w:

  An `nr_wave` after
  [`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)
  (and
  [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md),
  if used, so that QSF screen-outs are not counted as completes). Warns
  if screen-outs are unknown (no QSF, no `screen_out` column).

- ...:

  Predictors as `name = "Column"` or `name = nr_col(...)`.

- blocks:

  Optional ordered block map: a named list of export columns, one
  element per block in survey order. Used by
  [`nr_score_breakoff()`](https://pmpk20.github.io/nonResponder/reference/nr_score_breakoff.md)
  when surveyBurden exposure is not available. Export column order is
  never used as a proxy for survey order.

- qsf:

  Optional QSF for positions: a file path (read with
  [`surveyBurden::parse_qsf()`](https://pmpk20.github.io/surveyBurden/reference/parse_qsf.html),
  so surveyBurden is needed) or a data frame with `question_id` and
  `block_name`. Use the same QSF as
  [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)
  so block names match the periods at risk.

- auto:

  Auto-map Qualtrics built-in fields that every export has under the
  same name, for any predictor not given in `...`: `log_duration`
  (`Duration (in seconds)`), `mobile` and `device`
  (`MetaInfo_Operating System`: phones, tablets, desktops),
  `duplicate_flag` (`Q_DuplicateRespondent`, blank = 0), and
  `start_hour_band` and `weekend` (`StartDate`). The auto-mapped
  predictors are listed in a message. `FALSE` maps only what is given.

- recipes:

  Recipe table, default
  [nr_recipes](https://pmpk20.github.io/nonResponder/reference/nr_recipes.md).

- weights:

  Weight table, default
  [nr_weights](https://pmpk20.github.io/nonResponder/reference/nr_weights.md).

## Value

The `nr_wave` with `persons`, `map`, `levels` and `blocks`.

## Details

Positions: `entry` (before the first question: device, start time,
panel), a block (the predictor enters the break-off hazard only after
that block) or `completion_only` (never enters the break-off hazard). A
column's position is, in order: `nr_col(position = )`; its block in
`blocks`; its QSF block read from `qsf` through the export's ImportId
row; the recipe's default; failing all, unknown (treated as
completion-only by
[`nr_score_breakoff()`](https://pmpk20.github.io/nonResponder/reference/nr_score_breakoff.md)).
A mapped column whose QSF question is missing from `qsf` is an error,
never a silent default.

## Examples

``` r
f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
w <- nr_status(nr_read_qualtrics(f, id = "ID"), consent = "Consent", screen_out = FALSE)
#> Status: complete 2166, breakoff 834, preview 15.
w <- nr_map(w, age = "Age",
  female = nr_col("Gender", codes = c(Female = 1, Male = 0), missing = "Prefer not to say"),
  mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0), unmatched = "missing"),
  panel = "Panel",
  blocks = list(B1 = c("B1_Q1", "B1_Q2"), B2 = c("Age", "Gender", "Education")))
#> Auto-mapped Qualtrics fields: log_duration (Duration (in seconds)),
#> start_hour_band (StartDate), and weekend (StartDate).
#> ℹ Map a predictor yourself to override, or set `auto = FALSE`.
#> Matched 4 of 22 weighted predictors, carrying 27% of the total absolute
#> reference weight.
#> No mapped predictor with a non-null weight in: Commitment.
w$map
#> # A tibble: 7 × 9
#>   Predictor       Column      Type  Transform Winsorise Position Scores Weighted
#>   <chr>           <chr>       <chr> <chr>     <lgl>     <chr>    <chr>  <lgl>   
#> 1 age             Age         nume… none      TRUE      B2       prior… TRUE    
#> 2 female          Gender      bina… none      FALSE     B2       prior… TRUE    
#> 3 mobile          Device      bina… none      FALSE     entry    prior… TRUE    
#> 4 panel           Panel       cate… none      FALSE     entry    break… FALSE   
#> 5 log_duration    Duration (… nume… log       TRUE      complet… prior… TRUE    
#> 6 start_hour_band StartDate   cate… none      FALSE     entry    break… FALSE   
#> 7 weekend         StartDate   bina… none      FALSE     entry    break… FALSE   
#> # ℹ 1 more variable: N_Missing_Scored <int>
```
