# Changelog

## nonResponder 0.1.1

- First public release: documentation, citation, community guidance,
  startup banner, package website and cross-platform checks.

- The shipped prior now pools published literature only. Non-literature
  estimates have been removed. Demographic effects, standard errors,
  prior spreads and reference weights have been rebuilt. Pooling is
  unchanged: DerSimonian-Laird for k \>= 3, inverse-variance otherwise.

- The evidence inventory contains published sources only.

- New optional predictor `survey_evaluation`: an end-of-survey rating of
  the survey (higher = more positive), weight per SD -0.179 (SE 0.013),
  pooled from Rosche et al. (2025) and Kostadintcheva et al. (2025). Two
  studies, so `Prior_SD` is set wide (0.179). Optional: the score works
  without it. Mapping is described in the vignette.

- `realised_burden` stays a null weight; its `Conversion` now cites
  Mitchell and Jaeckle (2026), whose estimate is per task request, not
  per GfS+ point.

- `nr_evaluate(ineligible = )`: names a column flagging people who could
  not take part in the next wave (died, moved abroad, out of scope).
  They are left out of every metric and their outcome may be blank; the
  result gains `excluded`. Without the flag a missing outcome is still
  an error, now pointing to the argument.

- New
  [`nr_append()`](https://pmpk20.github.io/nonResponder/reference/nr_append.md):
  joins the probability, rank and percentile to any respondent dataset
  by response ID (a data frame, the raw export, or a cleaned CSV) and
  writes `<name>_with_nonresponse.csv`. Rows not scored are kept, blank;
  a Qualtrics export keeps its header rows.

- [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
  auto-maps Qualtrics built-in fields (`auto = TRUE`): `log_duration`,
  `mobile` and `device` (from `MetaInfo_Operating System`),
  `duplicate_flag`, `start_hour_band` and `weekend`. Predictors given in
  `...` win; `auto = FALSE` turns it off.

- New vignette, “Getting started”, including how to map a survey.

- `nr_write(columns = "minimal")` writes a CSV with only `ID` and
  `Probability_Of_Not_Responding_Next_Wave`, plus the README; no
  workbook.

- Break-offs that passed only a branch the export cannot settle (a quota
  check, a field set by JavaScript) now give a message, not a warning;
  the warning is kept for unresolved loops and routing conflicts.

- Shorter messages: the QSF reclassification gives the changed counts
  only, and surveyBurden’s own notes are summarised rather than
  repeated.

- [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)
  now calls `surveyBurden::respondent_burden(by = "block")`
  (`realised_exposure()` was removed from surveyBurden). An `exposure`
  table needs a `points` column; older tables with `shown_points` are
  still accepted. A CSV export’s ImportId row is passed on to
  surveyBurden.

- Screen-outs come from the QSF: with no `screen_out` column,
  [`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)
  takes them from the survey flow through
  [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md),
  which reclassifies statuses when run after
  [`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)
  (and errors if
  [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
  has already run). `nr_status(screen_out = FALSE)` declares a survey
  without screen-outs.
  [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
  warns if screen-outs are unknown.

- A non-consenter whom the survey then screened out is `no_consent`, not
  `screen_out`.

- `nr_col(blank = )` codes blank cells (e.g. `blank = 0` for a Qualtrics
  flag that is `"true"` or blank). By default blank is still missing.

- `codes` on a numeric predictor only adds mappings for text values:
  other values that read as numbers are used as numbers. Unparseable
  values still error (unless `unmatched = "missing"`), with a hint on
  `missing` and `codes`.

## nonResponder 0.1.0

- Skeleton: Qualtrics reader with response status, sourced retention
  benchmarks with
  [`nr_benchmark()`](https://pmpk20.github.io/nonResponder/reference/nr_benchmark.md),
  and
  [`nr_calibrate()`](https://pmpk20.github.io/nonResponder/reference/nr_calibrate.md).
- Scores:
  [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
  with typed recipes (`nr_recipes`,
  [`nr_col()`](https://pmpk20.github.io/nonResponder/reference/nr_col.md))
  and measurement positions; literature weights `nr_weights`; prior
  score
  [`nr_score_prior()`](https://pmpk20.github.io/nonResponder/reference/nr_score_prior.md);
  break-off transfer score
  [`nr_score_breakoff()`](https://pmpk20.github.io/nonResponder/reference/nr_score_breakoff.md)
  with the leakage rule, complexity control and recorded fallbacks;
  [`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md);
  [`nr_write()`](https://pmpk20.github.io/nonResponder/reference/nr_write.md)
  (CSV with a README caveat, and documented xlsx);
  [`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md);
  optional realised burden and break-off periods from surveyBurden with
  [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md).
- `nr_status(invited = )` marks completers who will not be invited.
