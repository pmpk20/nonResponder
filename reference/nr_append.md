# Add the predictions to your own respondent data

Joins the probability (and, by default, its rank and percentile) to any
respondent-level dataset by the Qualtrics response ID: the raw export,
or a cleaned file made from it. Every row of `data` is kept, in its
order; people who were not scored (break-offs, screen-outs,
quality-check fails, anyone not in the prediction) get blank columns.

## Usage

``` r
nr_append(
  pred,
  data,
  by = NULL,
  columns = c("Probability_Of_Not_Responding_Next_Wave",
    "Rank_1_Is_Most_Likely_To_Respond", "Percentile"),
  file = NULL,
  overwrite = FALSE
)
```

## Arguments

- pred:

  An `nr_prediction` from
  [`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md).

- data:

  A data frame, or the path to a CSV file.

- by:

  The column of `data` holding the Qualtrics response ID. `NULL`
  (default) looks for `ResponseId`, `response_id`, `ResponseID` or
  `Response_Id`.

- columns:

  Prediction columns to add (see the Column Guide of
  [`nr_write()`](https://pmpk20.github.io/nonResponder/reference/nr_write.md));
  `"all"` adds every column except the IDs.

- file:

  Where to write the joined CSV. `NULL`: next to `data` if it is a path,
  else nothing is written.

- overwrite:

  Replace an existing output file.

## Value

The joined data frame (invisibly when a file is written).

## Details

Given a file path, writes `<name>_with_nonresponse.csv` next to it (or
to `file`). A Qualtrics CSV export keeps its question-text and ImportId
header rows, so it can still be read with
[`nr_read_qualtrics()`](https://pmpk20.github.io/nonResponder/reference/nr_read_qualtrics.md);
any other CSV is read and written as a plain table, every value as text.

## Examples

``` r
if (FALSE) { # \dontrun{
nr_append(pr, "wave1_export.csv")         # writes wave1_export_with_nonresponse.csv
joined <- nr_append(pr, my_clean_data, by = "response_id")
} # }
```
