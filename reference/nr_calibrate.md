# Shift risk scores so their mean equals an assumed rate

Adds one constant `a` on the log-odds scale so that the mean predicted
probability equals the assumed rate. Ranks and slopes are unchanged.
This is mean matching to an assumed rate, not calibration against
outcomes.

## Usage

``` r
nr_calibrate(eta, rate, rate_source = NULL, outcome = "no_complete")
```

## Arguments

- eta:

  Risk scores on the log-odds scale.

- rate:

  An `nr_rate` (e.g. from
  [`nr_benchmark()`](https://pmpk20.github.io/nonResponder/reference/nr_benchmark.md))
  or a number with `rate_source`.

- rate_source:

  Required when `rate` is a number.

- outcome:

  Outcome definition the rate refers to.

## Value

Probabilities with attributes `intercept` and `rate`.

## Examples

``` r
p <- nr_calibrate(c(-1, 0, 2), 0.4, rate_source = "own judgement: example")
mean(p)
#> [1] 0.4
```
