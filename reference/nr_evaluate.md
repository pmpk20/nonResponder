# Score predictions against observed next-wave outcomes

Once the next wave is in: AUC, within-group concordance (e.g. within
panel), Brier score against constant-rate baselines (the assumed rate
and the observed rate), calibration intercept and slope, and decile
lift, for the mix, the prior score and the break-off score.

## Usage

``` r
nr_evaluate(
  pred,
  outcomes,
  group = NULL,
  id_col = "ID",
  outcome_col = "Did_Not_Respond",
  ineligible = NULL,
  issued = NULL,
  started = NULL,
  subgroups = NULL
)
```

## Arguments

- pred:

  An `nr_prediction` from
  [`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md).

- outcomes:

  A data frame with one row per participant: `id_col` and `outcome_col`
  (1 = did not respond, by the prediction's outcome definition; 0 =
  responded).

- group:

  Optional grouping for within-group C: a column of `pred$table` (e.g.
  `"Panel"`) or a vector in `pred$table` row order.

- id_col, outcome_col:

  Column names in `outcomes`.

- ineligible:

  Optional name of a column in `outcomes` flagging people who were not
  eligible for the next wave (died, moved abroad, out of scope): `TRUE`
  or 1 = ineligible. They are left out of every metric, as panel studies
  do when modelling attrition, and their outcome may be missing. Without
  it, any missing outcome is an error.

- issued:

  Name of a column in `outcomes` saying whether each person was issued
  (invited to) the next wave: `TRUE` or 1 = issued, `FALSE` or 0 = not
  issued, `NA` = not known. Only issued people are scored; the rest are
  left out and counted, because "no next-wave record" from someone who
  was never invited (or whose record cannot be linked) is not
  nonresponse (Watson and Cernat 2026). Without it, everyone is assumed
  issued, with a warning.

- started:

  Optional name of a column in `outcomes`: 1 = left a next-wave record
  (started), 0 = no record. Adds `stages`: each score judged on not
  starting (everyone issued) and on not completing among starters, since
  the two stages select different people (Distler, Coban and Trappmann
  2026). People with no record must have outcome 1.

- subgroups:

  Optional names of columns in `outcomes` (e.g.
  `c("Age_Band", "Education")`); their cross-classification is used for
  `subgroup_calibration`: observed vs mean predicted rate and AUC in
  each cell, so a score that is right on average but wrong for some
  groups shows.

## Value

An `nr_evaluation`: `metrics`, `deciles`, `fifths` (calibration by
predicted fifth), `components` (AUC of each family's contribution to the
prior score), `predictors` (per mapped predictor: the weight assumed and
the direction the data show; needs a prediction from
[`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md)),
`stages` and `subgroup_calibration` (when asked for), `exclusions`
(people left out, by reason: `ineligible`, `not_issued`,
`issued_unknown`) and `excluded` (their total).

## Examples

``` r
if (FALSE) { # \dontrun{
ev <- nr_evaluate(pr, outcomes, group = "Panel")
ev$metrics
# died or moved abroad before the next wave: outcome left blank, flagged
ev <- nr_evaluate(pr, outcomes, ineligible = "Ineligible")
# some people were never invited, or their invitation status is unknown
ev <- nr_evaluate(pr, outcomes, issued = "Issued")
ev$exclusions
} # }
```
