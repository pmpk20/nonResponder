# Describe how an export column becomes a predictor

Used inside
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md).
A bare column name is shorthand for `nr_col(column)`.

## Usage

``` r
nr_col(
  column,
  codes = NULL,
  missing = character(0),
  blank = NULL,
  unmatched = c("error", "missing"),
  position = NULL,
  type = NULL,
  transform = NULL,
  winsorise = NULL,
  scores = NULL
)
```

## Arguments

- column:

  Name of the export column.

- codes:

  Optional lookup from export values to the coding: a named numeric
  vector for binary and ordinal predictors (e.g.
  `c(Female = 1, Male = 0)`), or a named character vector giving the
  level of each value for a categorical predictor (the first level is
  the reference). For a numeric predictor, `codes` only adds mappings
  for text values (e.g. `c("16 years old" = 16)`): every other value
  that reads as a number is used as that number.

- missing:

  Export values that mean refused, not asked or unknown. Blank cells are
  missing unless `blank` is given. Missing values are set to the sample
  mean in the prior score and get a missing indicator in the break-off
  score.

- blank:

  The coding of blank (empty or `NA`) cells, for a column where blank
  means something, e.g. `blank = 0` for a Qualtrics flag that is either
  `"true"` or blank. `NULL` (default): blank cells are missing.

- unmatched:

  A value that is in neither `codes` nor `missing` (nor, for a numeric
  predictor, a number): `"error"` (default) or `"missing"`.

- position:

  Where the predictor was measured: `"entry"` (before the first
  question), `"completion_only"` (at the end, or a whole-interview
  measure such as total duration), or the name of the block that asks it
  (a name in the `blocks` map of
  [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md),
  or a QSF block name with
  [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)).
  If `NULL`: the block map, then the recipe.

- type:

  For predictors not in
  [nr_recipes](https://pmpk20.github.io/nonResponder/reference/nr_recipes.md):
  `"numeric"`, `"binary"`, `"ordinal"`, `"categorical"`, `"hour_band"`
  or `"weekend"`.

- transform:

  `"none"`, `"log"` or `"log1p"`, applied after coding.

- winsorise:

  Winsorise at the 1st and 99th percentiles, after the transform.

- scores:

  `"prior"`, `"breakoff"` or both. Default: both for predictors with a
  literature weight, the break-off score only otherwise.

## Value

An object of class `nr_col`.

## Examples

``` r
nr_col("Gender", codes = c(Female = 1, Male = 0), unmatched = "missing")
#> $column
#> [1] "Gender"
#> 
#> $codes
#> Female   Male 
#>      1      0 
#> 
#> $missing
#> character(0)
#> 
#> $blank
#> NULL
#> 
#> $unmatched
#> [1] "missing"
#> 
#> $position
#> NULL
#> 
#> $type
#> NULL
#> 
#> $transform
#> NULL
#> 
#> $winsorise
#> NULL
#> 
#> $scores
#> NULL
#> 
#> attr(,"class")
#> [1] "nr_col"
nr_col("Age", codes = c("16 years old" = 16), missing = "Prefer not to say")
#> $column
#> [1] "Age"
#> 
#> $codes
#> 16 years old 
#>           16 
#> 
#> $missing
#> [1] "Prefer not to say"
#> 
#> $blank
#> NULL
#> 
#> $unmatched
#> [1] "error"
#> 
#> $position
#> NULL
#> 
#> $type
#> NULL
#> 
#> $transform
#> NULL
#> 
#> $winsorise
#> NULL
#> 
#> $scores
#> NULL
#> 
#> attr(,"class")
#> [1] "nr_col"
nr_col("Q_DuplicateRespondent", type = "binary", codes = c(true = 1), blank = 0)
#> $column
#> [1] "Q_DuplicateRespondent"
#> 
#> $codes
#> true 
#>    1 
#> 
#> $missing
#> character(0)
#> 
#> $blank
#> [1] 0
#> 
#> $unmatched
#> [1] "error"
#> 
#> $position
#> NULL
#> 
#> $type
#> [1] "binary"
#> 
#> $transform
#> NULL
#> 
#> $winsorise
#> NULL
#> 
#> $scores
#> NULL
#> 
#> attr(,"class")
#> [1] "nr_col"
```
