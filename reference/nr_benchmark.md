# Choose an assumed nonresponse rate from published benchmarks

Selects rows of
[nr_retention_benchmarks](https://pmpk20.github.io/nonResponder/reference/nr_retention_benchmarks.md)
with the same outcome definition and panel type, starting at wave 1, and
a gap between `band[1] * gap_months` and `band[2] * gap_months`; keeps
one row per survey (closest gap, then the earliest later wave). The rate
is their median; the range is their minimum and maximum, a judgemental
spread of published values, not a confidence interval.

## Usage

``` r
nr_benchmark(panel_type, gap_months, outcome = "no_complete", band = c(0.5, 2))
```

## Arguments

- panel_type:

  One of the `Panel_Type` values in
  [nr_retention_benchmarks](https://pmpk20.github.io/nonResponder/reference/nr_retention_benchmarks.md).

- gap_months:

  Months between the waves.

- outcome:

  Outcome definition; only `"no_complete"` rows exist so far.

- band:

  Two positive multipliers (`band[1] <= band[2]`) defining the accepted
  gap window.

## Value

An `nr_rate` object.

## Examples

``` r
nr_benchmark("probability_interviewer", gap_months = 18)
#> Assumed next-wave nonresponse: 0.197 (range 0.180 to 0.297: a judgemental spread of published values, not a confidence interval)
#> Outcome: no_complete
#> Source: nr_benchmark('probability_interviewer', 18): median of English Longitudinal Study of Ageing; Millennium Cohort Study; Understanding Society Innovation Panel
```
