# Published wave-on-wave retention benchmarks

One row per published estimate of next-wave nonresponse among
respondents to an earlier wave. Used by
[`nr_benchmark()`](https://pmpk20.github.io/nonResponder/reference/nr_benchmark.md)
to choose an assumed overall rate. Provisional: compiled 2026-10-06 from
a review that stopped early; no published recontact figures were found
for commercial marketplace panels.

## Usage

``` r
nr_retention_benchmarks
```

## Format

A tibble with columns `Survey`, `Country`, `Panel_Type` (`opt_in_multi`,
`opt_in_single`, `probability_online`, `probability_interviewer`,
`probability_other`), `Mode`, `Wave_From`, `Wave_To`, `Gap_Months`,
`Outcome_Definition`, `Base`, `Nonresponse_Rate` (0 to 1), `Computed`
(rate computed from published counts), `Citation`, `DOI_Or_URL`, `Note`.
