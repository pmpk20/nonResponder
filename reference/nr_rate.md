# Construct an assumed overall nonresponse rate

Construct an assumed overall nonresponse rate

## Usage

``` r
nr_rate(
  rate,
  rate_source,
  outcome = "no_complete",
  low = NA_real_,
  high = NA_real_,
  rows = NULL,
  range_type = c("spread", "prediction_interval"),
  model = NULL
)
```

## Arguments

- rate:

  Assumed share of wave-1 completers who will not respond, in (0, 1).

- rate_source:

  Where the number comes from: a citation, or "own judgement: ..." with
  the reasoning.

- outcome:

  `"no_complete"` (did not complete the next wave) or `"no_record"`
  (left no next-wave record).

- low, high:

  Optional ends of a judgemental range (rate scenarios): give both or
  neither, with `low <= rate <= high`.

- rows:

  Optional benchmark rows behind the rate.

- range_type:

  What `low` and `high` are: `"spread"` (a judgemental spread of
  published values) or `"prediction_interval"` (from
  [`nr_rate_model()`](https://pmpk20.github.io/nonResponder/reference/nr_rate_model.md)).

- model:

  Optional fitted model behind the rate.

## Value

An object of class `nr_rate`.

## Examples

``` r
nr_rate(0.5, rate_source = "own judgement: similar panel last year")
#> Assumed next-wave nonresponse: 0.500
#> Outcome: no_complete
#> Source: own judgement: similar panel last year
```
