# Write predictions to CSV and a documented xlsx workbook

Writes `<path>.csv` (the ranked table), `<path>_README.txt` (the caveat
that these are assumed rankings, not validated predictions, with the
rate, its source and the outcome definition) and `<path>.xlsx` with
three tabs: `Risk Scores` (the table, under a one-line caveat),
`Column Guide` (what each column means) and `About` (what the scores
are, the rate and its source, the benchmark rows behind it, the weights,
the break-off model and its fallbacks, exposure quality).

## Usage

``` r
nr_write(pred, path, overwrite = FALSE, columns = c("full", "minimal"))
```

## Arguments

- pred:

  An `nr_prediction` from
  [`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md).

- path:

  File path without extension (a `.csv` or `.xlsx` ending is dropped).
  The folder must exist.

- overwrite:

  Replace existing files.

- columns:

  `"full"` (default): all columns, plus the workbook. `"minimal"`: a CSV
  with only `ID` and `Probability_Of_Not_Responding_Next_Wave`, plus the
  README; no workbook.

## Value

The file paths (CSV, workbook, README; no workbook for `"minimal"`),
invisibly.

## Examples

``` r
if (FALSE) { # \dontrun{
nr_write(pr, "risk_scores")
nr_write(pr, "risk_scores", columns = "minimal")
} # }
```
