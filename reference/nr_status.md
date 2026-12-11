# Classify every response's status

Statuses, in order of precedence: `preview`, `test` (from
`DistributionChannel`, or from the Qualtrics `Status` column when
`DistributionChannel` is absent), `spam` (Qualtrics `Status` 8, 9 or 12,
or text containing "spam"), `no_consent` (user-supplied consent column
not passed, even if the survey then ended early), `screen_out` (see
below), `breakoff` (consented, not finished), `complete` (consented,
finished, not screened out). Several completes for one participant are
an error unless `duplicates` picks a rule. Nothing is classified by a
silent default: unrecognised values are errors.

## Usage

``` r
nr_status(
  w,
  consent = NULL,
  consent_pass = "1",
  screen_out = NULL,
  duplicates = c("error", "first", "most_complete"),
  date_format = NULL,
  invited = NULL
)
```

## Arguments

- w:

  An `nr_wave` from
  [`nr_read_qualtrics()`](https://pmpk20.github.io/nonResponder/reference/nr_read_qualtrics.md)
  (optionally after
  [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)).

- consent:

  Name of the consent column, or `NULL` if there is none.

- consent_pass:

  Values of `consent` that mean consent was given (for a choice-text
  export, e.g. `"Yes"`).

- screen_out:

  Name of a column marking screen-outs, `NULL` (default) to take them
  from the QSF
  ([`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)),
  or `FALSE` to declare that the survey has no screen-outs. Accepted
  column values: `1`/`TRUE`/`Yes` (screened out) and
  `0`/`FALSE`/`No`/blank (not). A column (or `FALSE`) overrides the QSF.

- duplicates:

  `"error"`, `"first"` (earliest `RecordedDate`) or `"most_complete"`
  (highest `Progress`, then earliest).

- date_format:

  Format of `RecordedDate` if it is not ISO (`"%Y-%m-%d %H:%M:%S"`),
  e.g. `"%m/%d/%Y %H:%M"` after Excel re-saving. Only used to order
  duplicates.

- invited:

  Name of a column marking which completers will be invited to the next
  wave (`1`/`TRUE`/`Yes` invited, `0`/`FALSE`/`No` not, e.g. after
  quality checks), or `NULL` (all are). Completers not invited stay in
  the break-off model's training data but are not scored.

## Value

The `nr_wave` with a `status` table.

## Details

**Screen-outs.** Qualtrics records a response that the survey flow ended
early (an `EndSurvey` element) as finished, so `Finished` alone is not
trusted. Screen-outs come from the `screen_out` column if one is given,
else from the QSF flow through
[`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md).
The usual order is `nr_status()`, then
[`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)
(which reclassifies the responses the QSF flow screened out), then
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md);
[`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)
may also run first. If neither source is available by
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md),
screen-outs are counted as complete and
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
warns. A screen-out who did not consent is `no_consent`.

## Examples

``` r
f <- system.file("extdata", "nr_example_qualtrics.csv", package = "nonResponder")
w <- nr_read_qualtrics(f, id = "ID")
w <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first")
#> Status: complete 214, breakoff 60, screen_out 8, no_consent 6, test 2, preview
#> 10.
#> Dropped 3 duplicate completes (first).
w
#> <nr_wave> 300 responses, 22 columns, participant ID column 'ID'
#> Status: complete 214, breakoff 60, no_consent 6, screen_out 8, preview 10, test 2, spam 0 
#> Completers kept: 211
#> Completers to score (kept and invited): 211
# With the survey's QSF instead of a screen-out column:
if (FALSE) { # \dontrun{
w <- nr_status(nr_read_qualtrics("my_export.csv", id = "ResponseId"),
               consent = "Consent", consent_pass = "Yes")
w <- nr_add_burden(w, qsf = "my_survey.qsf")
} # }
```
