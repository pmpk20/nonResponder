# Read a Qualtrics export into an nr_wave

Accepts the current CSV export (column names, question text, ImportId
row), the legacy two-row export (an old `ResponseID` column is renamed
`ResponseId`), or an already-imported data frame (for example from
[`qualtRics::fetch_survey()`](https://docs.ropensci.org/qualtRics/reference/fetch_survey.html)).
Values are kept as character; original column names are kept. Take the
export after Qualtrics has closed partial responses: responses still in
progress are not in a standard export.

## Usage

``` r
nr_read_qualtrics(x, id)
```

## Arguments

- x:

  Path to a Qualtrics CSV, or a data frame.

- id:

  Name of the column holding the participant ID used to link waves.

## Value

An `nr_wave` object.

## Examples

``` r
f <- system.file("extdata", "nr_example_qualtrics.csv", package = "nonResponder")
w <- nr_read_qualtrics(f, id = "ID")
w
#> <nr_wave> 300 responses, 22 columns, participant ID column 'ID'
```
