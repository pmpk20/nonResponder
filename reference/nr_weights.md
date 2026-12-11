# Literature weights for the prior score

One row per predictor and outcome definition (`no_complete`,
`no_record`; the published effects do not distinguish them, so the
values are the same). `Effect` is the log-odds of next-wave nonresponse
per `Effect_Unit` in the source paper (per year, per category, per scale
point), so a per-year effect stays a per-year effect;
[`nr_score_prior()`](https://pmpk20.github.io/nonResponder/reference/nr_score_prior.md)
turns it into a weight per SD in the user's sample. Demographic effects
pool Frankel and Hillygus (2014) with later studies where the estimate
is on a comparable scale (Rosche et al. 2025; Kostadintcheva et al.
2025): DerSimonian-Laird random effects when three or more studies
exist, inverse-variance otherwise. Each row's `Conversion` gives the
inputs, k, tau and any assumption; `Prior_SD` adds tau.
`survey_evaluation` (an optional end-of-survey rating, per SD) rests on
two panels and has a deliberately wide `Prior_SD`. Rows with
`Evidence = "direction"` have only a published sign: they get the unit
weight U per SD (the median absolute per-SD weight of the effect rows
used), a convention, not an estimate. `Evidence = "null"` rows have
weight 0. The response-speed row (`log_duration`) is null since 2026-12:
its direction is learned from observed waves with
[`nr_update()`](https://pmpk20.github.io/nonResponder/reference/nr_update.md),
because speed and device partly reflect ability and age, not only
disengagement; the published value stays in `Conversion`.
`Reference_Weight_Per_SD` is `Effect` times a public reference SD
(mostly Census 2021, England and Wales; sources in
`data-raw/nr_weights.R`);
[`nr_map()`](https://pmpk20.github.io/nonResponder/reference/nr_map.md)
uses it only to report how much weight the mapped predictors carry.
`Prior_Mean`, `Prior_SD` and `Prior_Unit` are the prior that
[`nr_update()`](https://pmpk20.github.io/nonResponder/reference/nr_update.md)
combines with observed waves.

## Usage

``` r
nr_weights
```

## Format

A tibble with columns `Predictor`, `Outcome`, `Family` (`D` demographic,
`P` paradata, `C` commitment, `B` burden), `Evidence`, `Direction`,
`Effect`, `Effect_Unit`, `Standard_Error`, `Reference_Weight_Per_SD`,
`Conversion`, `Source_Population`, `Source_Outcome`, `Citation`,
`DOI_Or_URL`, `Prior_Mean`, `Prior_SD`, `Prior_Unit`.
