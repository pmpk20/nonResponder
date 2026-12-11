test_that("benchmark table is well formed", {
  b <- nr_retention_benchmarks
  expect_true(all(b$Nonresponse_Rate > 0 & b$Nonresponse_Rate < 1))
  expect_true(all(b$Panel_Type %in% c("opt_in_multi", "opt_in_single",
    "probability_online", "probability_interviewer", "probability_other")))
  expect_true(all(nzchar(b$DOI_Or_URL)))
})

test_that("nr_rate requires a source for a bare number", {
  expect_error(as_nr_rate(0.45), "rate_source")
  r <- as_nr_rate(0.45, rate_source = "own judgement: pilot")
  expect_s3_class(r, "nr_rate")
  expect_identical(r$rate, 0.45)
  expect_error(nr_rate(1.2, "x"), "between 0 and 1")
  expect_error(nr_rate(0, "x"), "between 0 and 1")
})

test_that("nr_benchmark returns median and range of one row per survey", {
  r <- nr_benchmark("probability_interviewer", gap_months = 18)
  expect_s3_class(r, "nr_rate")
  sel <- r$rows
  expect_equal(nrow(sel), length(unique(sel$Survey)))
  expect_equal(r$rate, stats::median(sel$Nonresponse_Rate))
  expect_equal(r$low, min(sel$Nonresponse_Rate))
  expect_equal(r$high, max(sel$Nonresponse_Rate))
  expect_match(r$rate_source, "Millennium Cohort Study|English Longitudinal")
})

test_that("nr_benchmark errors with nearest rows when fewer than two surveys match", {
  expect_error(nr_benchmark("opt_in_multi", gap_months = 24), "Nearest")
  r <- nr_benchmark("opt_in_multi", gap_months = 6)   # C19PRC (4 months) and COVID Future (4.7)
  expect_equal(nrow(r$rows), 2)
})

test_that("nr_benchmark rejects unknown panel types and outcomes", {
  expect_error(nr_benchmark("panel_of_cats", 6), "panel_type")
  expect_error(nr_benchmark("opt_in_multi", 6, outcome = "no_record"), "no_record")
})

test_that("nr_rate checks that low and high bracket the rate and come together", {
  expect_error(nr_rate(0.4, "x", low = 0.5, high = 0.6), "low")
  expect_error(nr_rate(0.4, "x", low = 0.2, high = 0.3), "high")
  expect_error(nr_rate(0.4, "x", low = 0.2), "together")
  expect_error(nr_rate(0.4, "x", high = 0.6), "together")
  expect_no_error(nr_rate(0.4, "x", low = 0.4, high = 0.4))
  expect_no_error(nr_rate(0.4, "x", low = 0.2, high = 0.6))
})

test_that("nr_benchmark validates band", {
  for (b in list("a", 1, c(0.5, 2, 3), c(-1, 2), c(0, 2), c(2, 0.5), c(NA, 2))) {
    expect_error(nr_benchmark("probability_interviewer", 18, band = b), "band")
  }
})

test_that("nr_rate_model predicts the level from design features with a prediction interval", {
  r <- nr_rate_model("opt_in_multi", gap_months = 6)
  expect_s3_class(r, "nr_rate")
  expect_identical(r$range_type, "prediction_interval")
  expect_true(r$low < r$rate && r$rate < r$high)
  b <- r$rows
  expect_true(all(b$Wave_From == 1L & b$Outcome_Definition == "no_complete"))
  # Hand fit: logit rate on log gap and recruitment, each survey weighted once.
  wt <- 1 / as.numeric(table(b$Survey)[b$Survey])
  f <- stats::lm(stats::qlogis(Nonresponse_Rate) ~ log(Gap_Months) + Recruitment, data = b, weights = wt)
  nd <- data.frame(Gap_Months = 6, Recruitment = "opt_in")
  expect_equal(r$rate, unname(stats::plogis(stats::predict(f, nd))))
  pi <- stats::predict(f, nd, interval = "prediction", level = 0.8, weights = 1)
  expect_equal(c(r$low, r$high), unname(stats::plogis(pi[1, 2:3])))
  expect_output(print(r), "prediction interval")
  expect_match(r$rate_source, "nr_rate_model")
  # Wider level, wider interval.
  r95 <- nr_rate_model("opt_in_multi", gap_months = 6, level = 0.95)
  expect_lt(r95$low, r$low); expect_gt(r95$high, r$high)
})

test_that("nr_rate_model takes extra rows and further design features", {
  ex <- data.frame(Survey = c("My panel W1-2", "My panel W2-3"), Panel_Type = "opt_in_multi",
                   Gap_Months = c(6, 6), Nonresponse_Rate = c(0.55, 0.40))
  r0 <- nr_rate_model("opt_in_multi", 6)
  r1 <- nr_rate_model("opt_in_multi", 6, extra = ex, first_wave_only = FALSE)
  expect_gt(r1$rate, r0$rate - 1)   # runs; the extra survey counts once
  expect_equal(sum(r1$rows$Survey == "My panel W1-2"), 1L)
  expect_equal(nrow(r1$rows), nrow(r0$rows) + 2L)
  # A new feature must exist in every row.
  expect_error(nr_rate_model("opt_in_multi", 6, formula = ~ Incentive), "design")
  expect_error(nr_rate_model("opt_in_multi", 6, formula = ~ Incentive, design = data.frame(Incentive = 1)),
               "benchmark rows have no column")
  expect_error(nr_rate_model("opt_in_multi", 6, formula = ~ log(Gap_Months) + Survey), "no value for")
  expect_error(nr_rate_model("nope", 6), "panel_type")
  expect_error(nr_rate_model("opt_in_multi", -1), "positive")
  expect_error(nr_rate_model("opt_in_multi", 6, extra = data.frame(Survey = "x")), "no column")
})

test_that("a model rate flows through nr_predict and nr_write with its own wording", {
  r <- nr_rate_model("opt_in_multi", gap_months = 6)
  pr <- nr_predict(panel_map(), rate = r)
  expect_equal(mean(pr$table$Probability_Prior), r$rate, tolerance = 1e-8)
  expect_equal(mean(pr$table$Probability_At_Rate_High), r$high, tolerance = 1e-6)
  expect_match(nonResponder:::readme_lines(pr, "x.csv")[6], "prediction interval")
})
