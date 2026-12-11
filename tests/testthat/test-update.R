# A minimal prediction with a prior score, built by hand.
fake_pred <- function(z, sd, seed_ids = "s") {
  n <- nrow(z)
  ids <- paste0(seed_ids, seq_len(n))
  terms <- tibble::tibble(Predictor = colnames(z), Family = "Demographic", Evidence = "effect",
                          Sd = sd[colnames(z)], Weight_Per_SD = 0)
  structure(list(table = tibble::tibble(ID = ids, Response_Id = ids),
                 prior = list(z = z, ids = tibble::tibble(Response_Id = ids, Participant_Id = ids),
                              terms = terms, unit_weight = 0.1),
                 outcome = "no_complete"), class = "nr_prediction")
}
sim_wave <- function(n, beta_age_year, base, seed, tag) {
  set.seed(seed)
  z <- cbind(age = stats::rnorm(n), female = stats::rnorm(n))
  sd <- c(age = 15, female = 0.5)
  y <- stats::rbinom(n, 1, stats::plogis(base + beta_age_year * 15 * z[, "age"]))
  list(pred = fake_pred(z, sd, tag), out = data.frame(ID = paste0(tag, seq_len(n)), Did_Not_Respond = y, Issued = TRUE))
}

test_that("a vague prior gives the maximum-likelihood fit; a tight prior stays put", {
  s <- sim_wave(4000, -0.05, 0.2, 1, "a")
  w <- nr_weights
  i <- w$Predictor %in% c("age", "female")
  w$Prior_SD[i] <- 100
  up <- suppressWarnings(nr_update(s$pred, s$out, weights = w, issued = "Issued"))
  x <- s$pred$prior$z * rep(c(15, 0.5), each = 4000)
  g <- stats::glm(s$out$Did_Not_Respond ~ x, family = stats::binomial())
  ch <- up$changes
  expect_equal(ch$Posterior_Mean, unname(stats::coef(g)[-1]), tolerance = 1e-3)
  expect_equal(ch$Posterior_SD, unname(sqrt(diag(stats::vcov(g)))[-1]), tolerance = 1e-2)
  expect_equal(ch$Unit, c("per year", "per category"))
  w$Prior_SD[i] <- 1e-4
  up2 <- suppressWarnings(nr_update(s$pred, s$out, weights = w, issued = "Issued"))
  expect_lt(max(abs(up2$changes$Posterior_Mean - up2$changes$Prior_Mean)), 5e-4)
})

test_that("updated weights go back into the table and can be updated again", {
  s <- sim_wave(3000, -0.05, 0, 2, "a")
  expect_warning(up <- nr_update(s$pred, s$out, issued = "Issued"), class = "nr_single_survey")
  w2 <- up$weights
  r <- w2[w2$Outcome == "no_complete" & w2$Predictor == "age", ]
  expect_identical(r$Evidence, "effect")
  expect_equal(r$Effect, up$changes$Posterior_Mean[1])
  expect_equal(r$Prior_SD, up$changes$Posterior_SD[1])
  expect_match(r$Conversion, "Updated by nr_update")
  expect_lt(r$Prior_SD, nr_weights$Prior_SD[nr_weights$Outcome == "no_complete" & nr_weights$Predictor == "age"])
  # Other outcome and unmapped predictors untouched.
  expect_identical(w2[w2$Outcome == "no_record", ], nr_weights[nr_weights$Outcome == "no_record", ])
  expect_identical(w2[w2$Predictor == "nonwhite", ], nr_weights[nr_weights$Predictor == "nonwhite", ])
  # Moves towards the simulated truth (-0.05 per year).
  expect_lt(abs(r$Effect + 0.05), abs(nr_weights$Effect[nr_weights$Predictor == "age"][1] + 0.05))
  # Second update shrinks the SD further.
  s2 <- sim_wave(3000, -0.05, 0, 3, "b")
  up2 <- suppressWarnings(nr_update(s2$pred, s2$out, weights = w2, issued = "Issued"))
  expect_lt(up2$changes$Posterior_SD[1], up$changes$Posterior_SD[1])
  expect_output(print(up2), "sensitivity")
})

test_that("pooling surveys uses one intercept per survey and does not warn", {
  a <- sim_wave(2000, -0.04, -1, 4, "a"); b <- sim_wave(2000, -0.04, 1, 5, "b")
  expect_no_warning(up <- nr_update(list(a$pred, b$pred), list(a$out, b$out), issued = "Issued"))
  expect_identical(up$surveys, 2L)
  expect_equal(up$n, 4000L)
  expect_lt(up$intercepts$Intercept[1], up$intercepts$Intercept[2])
  expect_error(nr_update(list(a$pred, b$pred), list(a$out), issued = "Issued"), "one")
  bad <- a$pred; bad$prior$z <- NULL
  expect_error(nr_update(bad, a$out, issued = "Issued"), "rescore")
})

test_that("nr_update works on a real prediction and its weights feed nr_predict", {
  pr <- panel_pred()
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  out$Issued <- TRUE
  up <- suppressWarnings(nr_update(pr, out, issued = "Issued"))
  expect_setequal(up$changes$Predictor, pr$prior$terms$Predictor)
  # Paradata start at 0 and are learned.
  expect_equal(up$changes$Prior_Mean[up$changes$Predictor == "log_duration"], 0)
  # Direction-only row: prior mean = sign x U.
  expect_equal(up$changes$Prior_Mean[up$changes$Predictor == "further_involvement"], -pr$prior$unit_weight)
  pr2 <- nr_predict(panel_map(), 0.4, rate_source = "test", weights = up$weights)
  expect_equal(mean(pr2$table$Probability_Prior), 0.4, tolerance = 1e-8)
  tm <- pr2$prior$terms
  expect_equal(tm$Weight_Per_SD[tm$Predictor == "log_duration"],
               up$changes$Posterior_Mean[up$changes$Predictor == "log_duration"])
})
