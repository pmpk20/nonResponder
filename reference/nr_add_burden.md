# Add realised burden, break-off periods and screen-outs from surveyBurden

Calls `surveyBurden::respondent_burden(by = "block")` on the raw
responses (all of them, before any filtering) and turns the result into
periods at risk of break-off: the QSF blocks each respondent was routed
into and shown. Also adds realised burden shown (`realised_burden`,
`realised_share_loops`) as predictors. Needs surveyBurden (0.2.0 or
later, with `respondent_burden()`); without it this is an error, never a
silent skip. A per-block table made earlier (the columns of
`respondent_burden(by = "block")`) can be passed as `exposure` instead,
which does not need surveyBurden.

## Usage

``` r
nr_add_burden(
  w,
  qsf = NULL,
  exposure = NULL,
  id_col = "ResponseId",
  furthest = c("answered", "column"),
  furthest_col = NULL,
  loop_iterations = c("driver", "observed"),
  embedded = NULL
)
```

## Arguments

- w:

  An `nr_wave`.

- qsf:

  Path to the survey's QSF file (or a `qsf_raw` object).

- exposure:

  Optional per-block table instead of `qsf`, with columns `response_id`,
  `block_name`, `flow_order`, `routed_in`, `displayed`, `exit_block`,
  `outcome` and `points` (as from
  `surveyBurden::respondent_burden(by = "block")`). A table from older
  surveyBurden versions with `shown_points` instead of `points` is also
  accepted.

- id_col, furthest, furthest_col, loop_iterations, embedded:

  Passed to
  [`surveyBurden::respondent_burden()`](https://pmpk20.github.io/surveyBurden/reference/respondent_burden.html).

## Value

The `nr_wave` with `exposure`, `person_period`, `burden` and
`exposure_quality` (and `status` recomputed if
[`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)
ran first).

## Details

**Screen-outs.** Qualtrics records a response ended by an `EndSurvey`
element of the survey flow as finished. `respondent_burden()` classifies
each response as `"complete"`, `"breakoff"` or `"screen_out"` from the
QSF flow, and
[`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)
uses that classification for screen-outs unless a `screen_out` column
(or `screen_out = FALSE`) was given. Run `nr_add_burden()` after
[`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)
and before
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md):
it recomputes the statuses with the same
[`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)
settings (it may also run before
[`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)).
After
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
a change of status is an error: run
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
again. A screen-out who did not consent stays `no_consent`.

When the export was read from a CSV with its ImportId row, that row is
passed on, so every column is matched to its QSF question whatever it is
called.

Respondents with unresolved loops, branches or routing conflicts are
counted; if more than 5% of break-offs are affected,
[`nr_score_breakoff()`](https://pmpk20.github.io/nonResponder/reference/nr_score_breakoff.md)
warns.

## Examples

``` r
if (FALSE) { # \dontrun{
w <- nr_read_qualtrics("my_export.csv", id = "ResponseId")
w <- nr_status(w, consent = "Consent", consent_pass = "Yes")
w <- nr_add_burden(w, qsf = "my_survey.qsf")
} # }
```
