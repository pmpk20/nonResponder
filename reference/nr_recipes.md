# Predictor recipes

How each predictor known to the package is typed and coded: `Type`
(`numeric`, `binary`, `ordinal`, `categorical`, or `hour_band` and
`weekend`, derived from a start date-time column), `Unit`, `Transform`
(`none`, `log`, `log1p`, applied after coding), `Winsorise` (at the 1st
and 99th percentiles, after the transform), and `Default_Position`
(`entry`, `completion_only`, or `NA` when it depends on the
questionnaire). See
[`nr_col()`](https://pmpk20.github.io/nonResponder/reference/nr_col.md)
and
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md).

## Usage

``` r
nr_recipes
```

## Format

A tibble with columns `Predictor`, `Type`, `Unit`, `Transform`,
`Winsorise`, `Default_Position`, `Description`.
