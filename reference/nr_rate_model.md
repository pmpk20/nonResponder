# Predict the overall nonresponse rate from survey design features

The level of next-wave nonresponse (how many) is a property of the
survey design, separate from individual rankings. This fits a small
meta-regression of published rates on design features,
`logit(rate) ~ formula`, across
[nr_retention_benchmarks](https://pmpk20.github.io/nonResponder/reference/nr_retention_benchmarks.md)
(plus any rows you add, e.g. your own earlier waves), and predicts the
rate for your survey with a prediction interval. Use the result as
`rate` in
[`nr_predict()`](https://pmpk20.github.io/nonResponder/reference/nr_predict.md):
the individual scores (who) stay separate from the level.

## Usage

``` r
nr_rate_model(
  panel_type,
  gap_months,
  design = NULL,
  formula = ~log(Gap_Months) + Recruitment,
  extra = NULL,
  outcome = "no_complete",
  level = 0.8,
  first_wave_only = TRUE
)
```

## Arguments

- panel_type, gap_months:

  Your survey's panel type (as in
  [nr_retention_benchmarks](https://pmpk20.github.io/nonResponder/reference/nr_retention_benchmarks.md))
  and gap in months.

- design:

  Optional one-row data frame of further design features of your survey
  named in `formula`.

- formula:

  Right-hand side of the model, on the logit of the rate.

- extra:

  Optional extra benchmark rows with at least `Survey`, `Panel_Type`,
  `Gap_Months`, `Nonresponse_Rate` (and `Outcome_Definition`,
  `Wave_From`, defaulting to the requested outcome and 1).

- outcome:

  Outcome definition.

- level:

  Coverage of the prediction interval.

- first_wave_only:

  Use only rows starting at wave 1.

## Value

An `nr_rate` whose `low` and `high` are a prediction interval and whose
`model` is the fitted `lm` (attribute `level`).

## Details

Rows from the same survey are down-weighted so each survey counts once.
The coefficients are associations across published surveys, not causal
effects of design choices (Klingwort, Bakker and Toepoel 2026). With few
rows the interval is wide; that is the honest answer.

Derived features available to `formula`: `Recruitment` (`opt_in` for
`opt_in_*` panel types, otherwise `probability`) and `Interviewer`
(`TRUE` for `probability_interviewer`). Any other column you put in
`formula` must exist in every row, including those of `extra` and
`design`.

## Examples

``` r
r <- nr_rate_model("opt_in_multi", gap_months = 6)
r
#> Assumed next-wave nonresponse: 0.332 (range 0.115 to 0.655: an 80% prediction interval for a new survey from a design-level model of published rates (associations across surveys, not causal effects))
#> Outcome: no_complete
#> Source: nr_rate_model('opt_in_multi', 6): logit(rate) ~log(Gap_Months) + Recruitment fitted to 11 rows from 10 surveys
summary(r$model)
#> 
#> Call:
#> stats::lm(formula = stats::update(formula, Logit_Rate ~ .), data = b, 
#>     weights = b$Survey_Weight)
#> 
#> Weighted Residuals:
#>     Min      1Q  Median      3Q     Max 
#> -1.1615 -0.3740 -0.1289  0.3918  1.5339 
#> 
#> Coefficients:
#>                        Estimate Std. Error t value Pr(>|t|)  
#> (Intercept)             -0.9923     0.4904  -2.024   0.0776 .
#> log(Gap_Months)          0.1641     0.3325   0.493   0.6350  
#> Recruitmentprobability  -0.7364     0.7377  -0.998   0.3474  
#> ---
#> Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1
#> 
#> Residual standard error: 0.8085 on 8 degrees of freedom
#> Multiple R-squared:  0.1196, Adjusted R-squared:  -0.1006 
#> F-statistic: 0.5432 on 2 and 8 DF,  p-value: 0.6009
#> 
```
