test_that("ambiguous day/month date-times are an error, not read day-first", {
  expect_error(nonResponder:::parse_time(c("05/01/2026 09:30", "06/02/2026 10:00"), "StartDate"),
               "ambiguous")
  t <- nonResponder:::parse_time(c("13/01/2026 09:30", "06/02/2026 10:00"), "StartDate")
  expect_equal(t[1], as.numeric(as.POSIXct("2026-01-13 09:30", tz = "UTC")))
  t2 <- nonResponder:::parse_time(c("01/13/2026 09:30", "06/02/2026 10:00"), "StartDate")
  expect_equal(t2[1], as.numeric(as.POSIXct("2026-01-13 09:30", tz = "UTC")))
})

test_that("per-SD weights use the SD of observed values, not after mean imputation", {
  w <- panel_wave()
  comp <- which(w$status$Status == "complete")
  set.seed(3)
  w$responses$`Duration (in seconds)`[sample(comp, round(0.3 * length(comp)))] <- ""
  wm <- panel_map(w)
  s <- suppressMessages(nr_score_prior(wm))
  v <- wm$persons$log_duration[wm$persons$Score]
  lim <- stats::quantile(v, c(0.01, 0.99), na.rm = TRUE, names = FALSE)
  v <- pmin(pmax(v, lim[1]), lim[2])
  expect_equal(s$terms$Sd[s$terms$Predictor == "log_duration"], stats::sd(v, na.rm = TRUE), tolerance = 1e-10)
})

test_that("nr_evaluate errors on duplicated IDs in outcomes", {
  pr <- panel_pred()
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  out <- rbind(out, out[1, ])
  expect_error(nr_evaluate(pr, out), "duplicate")
})
