# Getting started: from a Qualtrics export to next-wave risk scores

nonResponder takes one finished wave of a Qualtrics panel survey and
gives each completer an assumed probability of **not** answering the
next wave, before that wave is fielded. The probabilities are rankings
set to an assumed overall rate, not validated predictions: score them
with
[`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md)
once the next wave’s outcomes exist.

## What you need

1.  The wave’s **CSV export** from Qualtrics (Data & Analysis \> Export
    \> CSV, with the default three header rows). The third row
    (ImportIds) links each column to its question in the QSF.
2.  The survey’s **QSF** (Survey \> Tools \> Import/Export \> Export
    survey). With surveyBurden installed, the QSF gives each
    respondent’s route through the survey, the screen-outs, and where
    each question was asked.
3.  Optionally, a list of who passed your **quality checks**, so only
    the people you will invite are scored.

## The pipeline

``` r

library(nonResponder)

w  <- nr_read_qualtrics("wave1_export.csv", id = "ResponseId")
w  <- nr_status(w, consent = "Consent", consent_pass = "Yes", invited = "QC_Passed")
w  <- nr_add_burden(w, qsf = "wave1.qsf")           # routes, screen-outs, burden
w  <- nr_map(w, age = "Age", panel = "Source", qsf = "wave1.qsf")
pr <- nr_predict(w, rate = nr_benchmark("opt_in_multi", gap_months = 6))
nr_write(pr, "risk_scores", columns = "minimal")     # ID + probability
nr_append(pr, "wave1_export.csv")                    # your data + probability
```

| Step | What it does |
|----|----|
| [`nr_read_qualtrics()`](https://pmpk20.github.io/nonResponder/reference/nr_read_qualtrics.md) | Reads the export. `ResponseId` is unique in every Qualtrics export, so it is the safest ID. |
| [`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md) | Classifies every response: complete, break-off, no consent, screen-out, preview, test, spam. `invited` names a column (1/0) of who will be invited to the next wave. |
| [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md) | Rebuilds each respondent’s route from the QSF; finds screen-outs (Qualtrics records them as finished); adds realised burden. |
| [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md) | Turns export columns into predictors. |
| [`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md) | Mixes a literature-based prior score with a score from this wave’s break-offs, set to the assumed rate. |
| [`nr_append()`](https://pmpk20.github.io/nonResponder/reference/nr_append.md) | Adds the probability to your own data (raw export or cleaned file), matched by response ID; writes `<name>_with_nonresponse.csv`. |
| [`nr_write()`](https://pmpk20.github.io/nonResponder/reference/nr_write.md) | Writes the CSV (`columns = "minimal"` for ID and probability only) and a README stating what the numbers are. |

## Mapping your survey

[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
**auto-maps** the fields every Qualtrics export has under the same name:
`Duration (in seconds)`, `MetaInfo_Operating System` (phone, tablet,
desktop), `Q_DuplicateRespondent` and `StartDate`. It lists what it
mapped; map a predictor yourself to override it, or set `auto = FALSE`.

Everything else depends on how your survey asks it, so you map it. The
predictors with a published effect are in `nr_weights`:

``` r

library(nonResponder)
#> nonResponder 0.1.1
#> W1 o o o o -> W2 o . o o -> W3 o . ? .
#> o present   . absent   ? at risk
#> Assumed Next-Wave Nonresponse Risks for Panel Surveys
#> Docs: https://pmpk20.github.io/nonResponder/
#> Please cite: King P (2026). nonResponder: Assumed Next-Wave Nonresponse
#> Risks for Panel Surveys. R package version 0.1.1,
#> https://github.com/pmpk20/nonResponder.
#> Use citation("nonResponder") for BibTeX.
w <- nr_weights[nr_weights$Outcome == "no_complete", ]
w[w$Evidence != "null", c("Predictor", "Family", "Evidence", "Effect", "Effect_Unit")]
#>              Predictor Family  Evidence       Effect              Effect_Unit
#> 1                  age      D    effect -0.005735487                 per year
#> 2               female      D    effect -0.004455400             per category
#> 3       education_1to5      D    effect -0.122597918 per point on a 1-5 scale
#> 4             nonwhite      D    effect  0.209036792             per category
#> 5             employed      D    effect -0.123701589             per category
#> 6             own_home      D    effect -0.102499866             per category
#> 7          lives_alone      D    effect  0.299653465             per category
#> 8           n_children      D    effect  0.106802974                per child
#> 9       income_missing      D    effect  0.587257732             per category
#> 11              mobile      P    effect  0.462035460             per category
#> 17   consent_household      C direction           NA             per category
#> 18 further_involvement      C direction           NA             per category
#> 19   final_comment_any      C    effect -0.190000000             per category
#> 20   survey_evaluation      C    effect -0.178618638                   per SD
```

A bare column name works when the column already holds the coding
(numbers, or 0/1). Otherwise use
[`nr_col()`](https://pmpk20.github.io/nonResponder/reference/nr_col.md)
to say how each answer is coded:

``` r

nr_map(w,
  # numbers, with text answers mapped or set to missing
  age = nr_col("Age", codes = c("16 years old" = 16), missing = "Prefer not to say"),
  # binary: list the answers; anything else is an error unless unmatched = "missing"
  female = nr_col("Gender", codes = c(Female = 1, Male = 0), unmatched = "missing"),
  # ordinal 1-5 scale
  education_1to5 = nr_col("Education", unmatched = "missing", codes = c(
    "No qualifications" = 1, "GCSE" = 2, "A-level" = 3, "Degree" = 4, "Postgraduate" = 5)),
  # a flag that is "true" or blank
  consent_household = nr_col("HH_Consent", codes = c(true = 1), blank = 0),
  # a categorical predictor for the break-off score only (no literature weight)
  panel = "Source",
  qsf = "wave1.qsf")
```

Tips:

- **Unknown answers are errors, not silent guesses.** The error lists
  the answers it could not code; add them to `codes` or `missing`, or
  set `unmatched = "missing"`.
- **Many answers, one rule.** Build `codes` from the column’s own
  values, e.g. income refused = 1, any band = 0:
  `inc <- unique(w$responses$Income); codes <- setNames(as.numeric(inc == "Prefer not to say"), inc)`.
- **Predictors built from several columns** (e.g. lives alone = no other
  adults and no children): add the column to `w$responses` before
  [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
  and give its position with `nr_col(position = )`, since it has no QSF
  question.
- **Read the coverage message.** “Matched 14 of 14 weighted predictors,
  carrying 100% of the total absolute reference weight” means the mapped
  predictors carry all the published effects that the table holds.

### An end-of-survey rating: `survey_evaluation` (optional)

If your survey ends with a rating of the survey itself (did you enjoy
it, was it interesting, was it too long), map it to `survey_evaluation`.
Code it so that **higher means a more positive experience**; reverse a
burden rating. Any scale works, because the weight is per SD of your own
sample. The prior rests on two panels only (Rosche et al. 2025;
Kostadintcheva et al. 2025), so treat it as provisional. Leave it out if
you have no such item: the score works without it.

``` r

# "How much did you enjoy this survey?" 1 (not at all) to 5 (very much)
nr_map(w, survey_evaluation = "Enjoy")
# "Was this survey too long?" yes / no: reverse it
nr_map(w, survey_evaluation = nr_col("TooLong", codes = c(No = 1, Yes = 0), unmatched = "missing"))
```

## Worked example

The package ships a small synthetic panel without a QSF, so it gives an
ordered block map instead:

``` r

f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
w <- nr_read_qualtrics(f, id = "ID")
w <- nr_status(w, consent = "Consent", screen_out = FALSE)
#> Status: complete 2166, breakoff 834, preview 15.
w <- nr_map(w,
  age = "Age",
  female = nr_col("Gender", codes = c(Female = 1, Male = 0), missing = "Prefer not to say"),
  mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0), unmatched = "missing"),
  panel = "Panel",
  blocks = list(B1 = c("B1_Q1", "B1_Q2"), B2 = c("Age", "Gender", "Education"),
                B3 = c("B3_Q1", "B3_Q2"), B4 = c("B4_Q1", "B4_Q2"),
                B5 = c("B5_Q1", "Further", "Comment")))
#> Auto-mapped Qualtrics fields: log_duration (Duration (in seconds)),
#> start_hour_band (StartDate), and weekend (StartDate).
#> ℹ Map a predictor yourself to override, or set `auto = FALSE`.
#> Matched 4 of 22 weighted predictors, carrying 27% of the total absolute
#> reference weight.
#> No mapped predictor with a non-null weight in: Commitment.
pr <- nr_predict(w, rate = nr_benchmark("opt_in_multi", gap_months = 6))
head(pr$table[, c("ID", "Probability_Of_Not_Responding_Next_Wave")])
#> # A tibble: 6 × 2
#>   ID     Probability_Of_Not_Responding_Next_Wave
#>   <chr>                                    <dbl>
#> 1 S02357                                   0.387
#> 2 S02549                                   0.387
#> 3 S01890                                   0.388
#> 4 S00585                                   0.394
#> 5 S00170                                   0.394
#> 6 S00998                                   0.394
```

## After the next wave

Once the next wave closes, give
[`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md)
one row per scored person with whether they responded. It reports
discrimination (AUC), calibration and how the assumed rate compared with
the observed one.

People who could not take part in the next wave (died, moved abroad, out
of scope) should not count as nonrespondents. Leave their outcome blank
and flag them; they are left out of every metric:

``` r

ev <- nr_evaluate(pr, outcomes, ineligible = "Ineligible")
```

**Say who was invited.** “No next-wave record” from someone never
invited, or whose record cannot be linked, is not nonresponse. Add an
`Issued` column (TRUE, FALSE, or blank when unknown); only issued people
are scored, and `ev$exclusions` counts the rest. Without it,
[`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md)
warns.

**Look past one AUC.** `ev$fifths` compares predicted and observed rates
by predicted fifth. With a `Started` column (1 = left a next-wave
record), `ev$stages` scores not starting and not completing among
starters separately: the two stages select different people.
`subgroups =` gives calibration in each cell of a cross-classification,
such as age band by education. `ev$components` and `ev$predictors` show
which families and predictors carry signal, and whether each points the
way the weights assume.

``` r

ev <- nr_evaluate(pr, outcomes, issued = "Issued", started = "Started",
                  subgroups = c("Age_Band", "Education"))
```

## The overall rate

The rate matters more than the ranking for planning: it sets how many
people you expect to lose.
[`nr_rate_model()`](https://pmpk20.github.io/nonResponder/reference/nr_rate_model.md)
predicts it from design features with a meta-regression of published
rates, and gives a prediction interval rather than a spread. Add your
own earlier waves with `extra =` and further features (for example
incentive or length) with `formula =` and `design =`, once every row has
them. The coefficients are associations across surveys, not effects of
changing the design.

``` r

r <- nr_rate_model("opt_in_multi", gap_months = 6)
r
#> Assumed next-wave nonresponse: 0.332 (range 0.115 to 0.655: an 80% prediction interval for a new survey from a design-level model of published rates (associations across surveys, not causal effects))
#> Outcome: no_complete
#> Source: nr_rate_model('opt_in_multi', 6): logit(rate) ~log(Gap_Months) + Recruitment fitted to 11 rows from 10 surveys
```

## Learning from observed waves

Response speed (duration) has no assumed direction: it partly reflects
ability and age, not only disengagement. Once outcomes are in,
[`nr_update()`](https://pmpk20.github.io/nonResponder/reference/nr_update.md)
combines the literature prior with the data, with one intercept per
survey, and returns a weight table for
[`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md).
From one survey it warns: pool several before treating the result as a
default.

``` r

up <- nr_update(list(pr_a, pr_b), list(out_a, out_b), issued = "Issued")
up$changes
pr_next <- nr_predict(w_next, rate = r, weights = up$weights)
```
