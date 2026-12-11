# nonResponder

[![R-CMD-check](https://github.com/pmpk20/nonResponder/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/pmpk20/nonResponder/actions/workflows/R-CMD-check.yaml)
[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![Licence:
MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![ORCID](https://img.shields.io/badge/ORCID-0000--0001--8550--466X-A6CE39?logo=orcid)](https://orcid.org/0000-0001-8550-466X)

nonResponder is an R package for planning the next wave of a panel
survey. Give it a completed Qualtrics wave and it ranks current
respondents by their assumed risk of not taking part next time. It
combines published evidence with patterns of break-off within the
current wave, then scales the scores to an overall rate that you
explicitly assume.

Use the rankings to plan follow-up effort and compare rate assumptions.
The probabilities are **assumed risks, not validated predictions**.
Everything runs locally; no responses are sent to a service.

## A worked example

The package ships a fully simulated panel with 3,015 responses,
including 2,166 completers. This example maps demographics, device and
ordered survey blocks, then uses a published benchmark for a six-month
gap.

``` r

library(nonResponder)
f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
w <- nr_read_qualtrics(f, id = "ID")
w <- nr_status(w, consent = "Consent", screen_out = FALSE)
w <- nr_map(w,
  age = "Age",
  female = nr_col("Gender", codes = c(Female = 1, Male = 0), missing = "Prefer not to say"),
  mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0), unmatched = "missing",
                  scores = "prior"),
  device = "Device", panel = "Panel",
  log_duration = "Duration (in seconds)",
  blocks = list(B1 = c("B1_Q1", "B1_Q2"), B2 = c("Age", "Gender", "Education"),
                B3 = c("B3_Q1", "B3_Q2"), B4 = c("B4_Q1", "B4_Q2"),
                B5 = c("B5_Q1", "Further", "Comment")))
pr <- nr_predict(w, rate = nr_benchmark("opt_in_multi", gap_months = 6))
p <- pr$table$Probability_Of_Not_Responding_Next_Wave
print(data.frame(completers = length(p), assumed_rate = pr$rate$rate,
                 mean_risk = mean(p), minimum = min(p), maximum = max(p)),
      digits = 6)
```

``` text
  completers assumed_rate mean_risk  minimum  maximum
1       2166       0.5565    0.5565 0.386923 0.745546
```

This is executed output from version 0.1.1. The mean equals the assumed
rate by construction. The range illustrates the scoring workflow, not
predictive accuracy. `pr$table` contains individual scores, ranks, rate
scenarios and contributions. Write them locally with
`nr_write(pr, tempfile("risk-scores-"))`.

## Installation

``` r

# install.packages("pak")
pak::pak("pmpk20/nonResponder")

# or, with remotes
# install.packages("remotes")
remotes::install_github("pmpk20/nonResponder")
```

Optional realised burden needs
[surveyBurden](https://github.com/pmpk20/surveyBurden), which can be
installed with `pak::pak("pmpk20/surveyBurden")`.

Loading the package with
[`library(nonResponder)`](https://github.com/pmpk20/nonResponder)
prints:

``` text
nonResponder 0.1.1
W1 o o o o -> W2 o . o o -> W3 o . ? .
o present   . absent   ? at risk
Assumed Next-Wave Nonresponse Risks for Panel Surveys
Docs: https://pmpk20.github.io/nonResponder/
Please cite: King P (2026). nonResponder: Assumed Next-Wave Nonresponse
Risks for Panel Surveys. R package version 0.1.1,
https://github.com/pmpk20/nonResponder.
Use citation("nonResponder") for BibTeX.
```

## Where to start

| What you have | Start with | What you get |
|----|----|----|
| A Qualtrics export | [`nr_read_qualtrics()`](https://pmpk20.github.io/nonResponder/reference/nr_read_qualtrics.md) then [`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md) | responses and eligibility status |
| A survey definition (`.qsf`) | [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md) | optional realised burden and routing information |
| Columns ready to score | [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md) and [`nr_col()`](https://pmpk20.github.io/nonResponder/reference/nr_col.md) | typed predictors and coverage information |
| An assumed next-wave rate | [`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md) | probabilities, ranks and contributions |
| No rate assumption yet | [`nr_benchmark()`](https://pmpk20.github.io/nonResponder/reference/nr_benchmark.md) | a sourced benchmark to assess for suitability |
| Scores to save | [`nr_write()`](https://pmpk20.github.io/nonResponder/reference/nr_write.md) or [`nr_append()`](https://pmpk20.github.io/nonResponder/reference/nr_append.md) | local output with assumptions recorded |
| Observed next-wave outcomes | [`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md) | discrimination and calibration checks |
| Several observed waves | [`nr_update()`](https://pmpk20.github.io/nonResponder/reference/nr_update.md) | weights updated from those outcomes |

See
[`vignette("nonResponder")`](https://pmpk20.github.io/nonResponder/articles/nonResponder.md)
or the [getting-started
guide](https://pmpk20.github.io/nonResponder/articles/nonResponder.html).

## How it works

``` mermaid
flowchart LR
  read["Read: nr_read_qualtrics()"] --> status["Status: nr_status()"]
  status --> map["Map: nr_map()"]
  map --> predict["Predict: nr_predict()"]
  rate["Assumed rate: nr_benchmark()"] --> predict
  predict --> write["Write: nr_write()"]
  write --> evaluate["Evaluate later: nr_evaluate()"]
```

The prior score uses published effects in `nr_weights`, preserving their
natural units. Comparable demographic estimates use DerSimonian-Laird
random effects when k \>= 3, and inverse-variance pooling otherwise.
Direction-only and null evidence are explicitly labelled.

The break-off transfer score uses within-wave dropout patterns,
respecting when predictors were measured. The two scores are calibrated
to the assumed rate and mixed. If the break-off model cannot be fitted,
the result records a fallback to the prior alone.
[`nr_rate_model()`](https://pmpk20.github.io/nonResponder/reference/nr_rate_model.md)
offers a separate meta-regression of published benchmarks; individual
respondent scores do not estimate the overall rate.

## Limitations

- **These probabilities are assumed risk rankings scaled to an assumed
  rate, not validated predictions.** The method has not yet been
  validated against observed attrition.
- **The rate is never estimated from your current respondent data.** You
  must supply an assumption, directly or through published benchmarks. A
  plausible ranking cannot correct an unsuitable rate assumption.
- Published studies differ in populations, outcomes, timing and
  measurement. Scale conversions and transportability are assumptions,
  recorded in the weight table. Some evidence is from published working
  papers or preprints.
- Breaking off now may differ from declining a later invitation.
  Mapping, routing, missingness and the available predictors affect the
  rankings.
- Evaluate against later observed outcomes before treating the scores as
  evidence of predictive performance. Synthetic examples demonstrate the
  software, not validity on real surveys.

## Related packages

[surveyBurden](https://github.com/pmpk20/surveyBurden) measures survey
burden and supplies optional realised burden through
[`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md).
[surveyQC](https://github.com/pmpk20/surveyQC) checks response quality.

## Contributing

Questions, bug reports and pull requests are welcome through [GitHub
issues](https://github.com/pmpk20/nonResponder/issues). Read the
[contribution
guide](https://pmpk20.github.io/nonResponder/CONTRIBUTING.md) and [Code
of Conduct](https://pmpk20.github.io/nonResponder/CODE_OF_CONDUCT.md).
Use synthetic reproducible examples and never share real respondent
data.

## Citation

Run `citation("nonResponder")`, or see
[CITATION.cff](https://github.com/pmpk20/nonResponder/blob/main/CITATION.cff).

## Licence

MIT. Peter King, Institute for Transport Studies, University of Leeds.
