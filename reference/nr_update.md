# Update the prior weights with observed next-wave outcomes

Combines the literature prior in `weights` (`Prior_Mean`, `Prior_SD`,
`Prior_Unit`) with one or more scored waves whose next-wave outcomes are
known. The model is a logistic regression of nonresponse on the mapped
prior-score predictors with a separate intercept per survey (so
different overall levels do not leak into the weights) and the prior as
a normal distribution on each weight. It returns the posterior mode and
an approximate posterior SD (Laplace approximation), written back into a
weight table that
[`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md)
can use directly, and that can be updated again when the next wave
arrives.

## Usage

``` r
nr_update(
  pred,
  outcomes,
  weights = nonResponder::nr_weights,
  id_col = "ID",
  outcome_col = "Did_Not_Respond",
  ineligible = NULL,
  issued = NULL,
  intercept_sd = 10
)
```

## Arguments

- pred:

  An `nr_prediction` from
  [`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md),
  or a list of them (one per survey or wave).

- outcomes:

  A data frame of outcomes as in
  [`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md),
  or a list of them in the same order as `pred`.

- weights:

  Weight table to update, default
  [nr_weights](https://pmpk20.github.io/nonResponder/reference/nr_weights.md).

- id_col, outcome_col, ineligible, issued:

  As in
  [`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md);
  the same column names are used for every survey.

- intercept_sd:

  Prior SD of each survey's intercept (log-odds).

## Value

An `nr_update`: `weights` (the updated table), `changes` (prior and
posterior per updated predictor), `intercepts`, `n` and `surveys`.

## Details

One survey is a thin basis for changing weights that other surveys will
use: a single panel's quirks would be learned as if they were general.
With one survey `nr_update()` warns; treat the result as a sensitivity
analysis and pool several surveys (pass them together) before changing
defaults.

Weights are updated only for the prediction's outcome definition; for
stage-specific weights, score with `outcome = "no_record"` and update
with an outcome of not starting. Predictors not mapped in any wave keep
their prior. Direction-only rows enter with prior mean `Direction * U`
per SD (U from the first wave's prior score).

## Examples

``` r
if (FALSE) { # \dontrun{
up <- nr_update(pr, outcomes, issued = "Issued")
up$changes
pr2 <- nr_predict(w2, rate = r, weights = up$weights)
# pool several surveys
up <- nr_update(list(pr_a, pr_b), list(out_a, out_b))
} # }
```
