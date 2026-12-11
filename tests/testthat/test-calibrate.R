test_that("calibrated mean matches the rate and ranks are kept", {
  set.seed(1)
  eta <- rnorm(500)
  for (r in c(0.01, 0.2, 0.45, 0.8, 0.99)) {
    p <- nr_calibrate(eta, r, rate_source = "test")
    expect_equal(mean(p), r, tolerance = 1e-6)
    expect_identical(rank(p), rank(eta))
  }
})

test_that("constant scores give the rate for everyone", {
  p <- nr_calibrate(rep(0.3, 10), 0.45, rate_source = "test")
  expect_equal(as.numeric(p), rep(0.45, 10), tolerance = 1e-6)
})

test_that("calibration rejects bad input", {
  expect_error(nr_calibrate(c(1, NA), 0.4, rate_source = "t"), "missing")
  expect_error(nr_calibrate(numeric(0), 0.4, rate_source = "t"), "at least one")
  expect_error(nr_calibrate(1:3, 0.4), "rate_source")
})

test_that("calibration accepts an nr_rate from nr_benchmark", {
  r <- nr_benchmark("probability_interviewer", 18)
  p <- nr_calibrate(c(-1, 0, 1), r)
  expect_equal(mean(p), r$rate, tolerance = 1e-6)
  expect_identical(attr(p, "rate"), r)
})
