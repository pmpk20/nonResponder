test_that("prior score reproduces the hand computation (known answer)", {
  w <- panel_map()
  s <- nr_score_prior(w)
  P <- w$persons[w$persons$Score, ]
  wt <- nr_weights[nr_weights$Outcome == "no_complete", ]
  fill <- function(v) { v[is.na(v)] <- mean(v, na.rm = TRUE); v }
  ld <- P$log_duration
  q <- stats::quantile(ld, c(0.01, 0.99), names = FALSE)
  X <- cbind(age = P$age, female = fill(P$female), education_1to5 = fill(P$education_1to5),
             mobile = fill(P$mobile), log_duration = pmin(pmax(ld, q[1]), q[2]),
             further_involvement = fill(P$further_involvement))
  eff <- function(p) wt$Effect[wt$Predictor == p]
  # SDs of observed values (before mean imputation)
  sdo <- c(age = stats::sd(P$age, na.rm = TRUE), female = stats::sd(P$female, na.rm = TRUE),
           education_1to5 = stats::sd(P$education_1to5, na.rm = TRUE),
           mobile = stats::sd(P$mobile, na.rm = TRUE), log_duration = stats::sd(X[, "log_duration"]),
           further_involvement = stats::sd(P$further_involvement, na.rm = TRUE))
  wsd <- c(age = eff("age") * sdo[["age"]], female = eff("female") * sdo[["female"]],
           education_1to5 = eff("education_1to5") * sdo[["education_1to5"]],
           mobile = eff("mobile") * sdo[["mobile"]], log_duration = 0)   # speed: null row, weight 0
  U <- stats::median(abs(wsd[c("age", "female", "education_1to5", "mobile")]))   # effect rows only
  wsd <- c(wsd, further_involvement = -U)
  Z <- sweep(sweep(X, 2, colMeans(X), `-`), 2, sdo[colnames(X)], `/`)
  eta <- drop(Z %*% wsd[colnames(X)])
  expect_equal(unname(s$eta), unname(eta), tolerance = 1e-10)
  expect_equal(s$unit_weight, U)
  expect_equal(unname(rowSums(as.matrix(s$families))), unname(s$eta), tolerance = 1e-10)
  expect_equal(s$terms$Beta_Per_Unit[s$terms$Predictor == "age"], eff("age"))
  expect_equal(s$terms$Weight_Per_SD[s$terms$Predictor == "log_duration"], 0)
  expect_equal(s$z, Z, ignore_attr = TRUE)
  expect_identical(s$ids$Response_Id, P$Response_Id)
})

test_that("constant predictors are dropped with a message and the score still calibrates", {
  w <- panel_map()
  w$persons$further_involvement[w$persons$Score] <- 1
  expect_message(s <- nr_score_prior(w), "further_involvement")
  expect_false("further_involvement" %in% s$terms$Predictor)
  p <- nr_calibrate(s$eta, 0.4, rate_source = "test")
  expect_equal(mean(p), 0.4, tolerance = 1e-6)
})

test_that("no_record outcome uses its own rows and errors are clear", {
  s <- nr_score_prior(panel_map(), outcome = "no_record")
  expect_identical(s$outcome, "no_record")
  expect_error(nr_score_prior(panel_wave()), "nr_map")
  expect_error(nr_score_prior(panel_map(), outcome = "gone"), "should be one of")
})

test_that("optional survey_evaluation maps and scores per SD", {
  w <- panel_wave()
  set.seed(1)
  w$responses$Enjoy <- as.character(sample(1:5, nrow(w$responses), replace = TRUE))
  w <- suppressMessages(nr_map(w, age = "Age", survey_evaluation = "Enjoy", auto = FALSE))
  s <- nr_score_prior(w)
  ref <- nr_weights$Effect[nr_weights$Predictor == "survey_evaluation" & nr_weights$Outcome == "no_complete"]
  expect_equal(s$terms$Weight_Per_SD[s$terms$Predictor == "survey_evaluation"], ref)
  expect_identical(s$terms$Family[s$terms$Predictor == "survey_evaluation"], "Commitment")
  # Without it the score still runs.
  w2 <- suppressMessages(nr_map(panel_wave(), age = "Age", auto = FALSE))
  expect_false("survey_evaluation" %in% nr_score_prior(w2)$terms$Predictor)
})
