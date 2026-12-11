# Package index

## Read and status

Read survey exports and classify response status.

- [`nr_read_qualtrics()`](https://pmpk20.github.io/nonResponder/reference/nr_read_qualtrics.md)
  : Read a Qualtrics export into an nr_wave
- [`nr_status()`](https://pmpk20.github.io/nonResponder/reference/nr_status.md)
  : Classify every response's status

## Burden

Add optional realised respondent burden.

- [`nr_add_burden()`](https://pmpk20.github.io/nonResponder/reference/nr_add_burden.md)
  : Add realised burden, break-off periods and screen-outs from
  surveyBurden

## Mapping

Map survey columns to typed predictors.

- [`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
  : Map export columns to predictors
- [`nr_col()`](https://pmpk20.github.io/nonResponder/reference/nr_col.md)
  : Describe how an export column becomes a predictor

## Prediction

Combine prior and break-off scores at an assumed rate.

- [`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md)
  : Assumed probability of not responding to the next wave
- [`nr_score_prior()`](https://pmpk20.github.io/nonResponder/reference/nr_score_prior.md)
  : Literature-weighted prior score (score B)
- [`nr_score_breakoff()`](https://pmpk20.github.io/nonResponder/reference/nr_score_breakoff.md)
  : Break-off transfer score (score A)
- [`nr_benchmark()`](https://pmpk20.github.io/nonResponder/reference/nr_benchmark.md)
  : Choose an assumed nonresponse rate from published benchmarks
- [`nr_rate_model()`](https://pmpk20.github.io/nonResponder/reference/nr_rate_model.md)
  : Predict the overall nonresponse rate from survey design features

## Output

Write or append respondent risk scores.

- [`nr_write()`](https://pmpk20.github.io/nonResponder/reference/nr_write.md)
  : Write predictions to CSV and a documented xlsx workbook
- [`nr_append()`](https://pmpk20.github.io/nonResponder/reference/nr_append.md)
  : Add the predictions to your own respondent data

## Evaluation

Assess later outcomes and update predictor weights.

- [`nr_evaluate()`](https://pmpk20.github.io/nonResponder/reference/nr_evaluate.md)
  : Score predictions against observed next-wave outcomes
- [`nr_update()`](https://pmpk20.github.io/nonResponder/reference/nr_update.md)
  : Update the prior weights with observed next-wave outcomes

## Data

Inspect published weights, benchmarks and predictor recipes.

- [`nr_weights`](https://pmpk20.github.io/nonResponder/reference/nr_weights.md)
  : Literature weights for the prior score
- [`nr_retention_benchmarks`](https://pmpk20.github.io/nonResponder/reference/nr_retention_benchmarks.md)
  : Published wave-on-wave retention benchmarks
- [`nr_recipes`](https://pmpk20.github.io/nonResponder/reference/nr_recipes.md)
  : Predictor recipes

## Helpers

Specify an assumed rate and calibrate scores to it.

- [`nr_rate()`](https://pmpk20.github.io/nonResponder/reference/nr_rate.md)
  : Construct an assumed overall nonresponse rate
- [`nr_calibrate()`](https://pmpk20.github.io/nonResponder/reference/nr_calibrate.md)
  : Shift risk scores so their mean equals an assumed rate
- [`nonResponder`](https://pmpk20.github.io/nonResponder/reference/nonResponder-package.md)
  [`nonResponder-package`](https://pmpk20.github.io/nonResponder/reference/nonResponder-package.md)
  : nonResponder: predict next-wave nonresponse from one wave of a panel
  survey
