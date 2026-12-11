test_that("weights table carries natural-unit effects, evidence and sources", {
  w <- nr_weights
  expect_setequal(unique(w$Outcome), c("no_complete", "no_record"))
  expect_true(all(w$Evidence %in% c("effect", "direction", "null")))
  expect_true(all(w$Family %in% c("D", "P", "C", "B")))
  expect_false(anyNA(w$Effect[w$Evidence == "effect"]))
  expect_true(all(w$Effect[w$Evidence == "null"] == 0))
  expect_true(all(is.na(w$Effect[w$Evidence == "direction"])))
  expect_true(all(w$Direction[w$Evidence == "direction"] %in% c(-1, 1)))
  expect_equal(nrow(w[w$Outcome == "no_complete", ]), 22)
  expect_identical(w[w$Outcome == "no_complete", -2], w[w$Outcome == "no_record", -2])
  expect_true(all(nzchar(w$Citation)))
})

test_that("pooled effects match the inverse-variance formula and published conversions", {
  w <- nr_weights[nr_weights$Outcome == "no_complete", ]
  # Income missing: two studies, inverse-variance.
  b <- c(0.66, 0.48); se <- c(0.28, 0.34)
  expect_equal(w$Effect[w$Predictor == "income_missing"], sum(b / se^2) / sum(1 / se^2))
  expect_equal(w$Standard_Error[w$Predictor == "income_missing"], sqrt(1 / sum(1 / se^2)))
  # Paradata: prior mean 0, direction learned from data; published values kept in Conversion.
  pn <- w$Family == "P" & w$Predictor != "mobile"
  expect_true(all(w$Evidence[pn] == "null"))
  expect_true(all(w$Prior_Mean[pn] == 0 & w$Prior_SD[pn] == 0.5))
  expect_equal(w$Effect[w$Predictor == "mobile"], -log(0.630))
  expect_match(w$Conversion[w$Predictor == "log_duration"],
               sprintf("%.4f", -mean(c(-0.135, -0.172, -0.151)) * 0.23 / (0.8 * 0.2)), fixed = TRUE)
  expect_identical(w$Effect_Unit[w$Predictor == "log_duration"], "per SD")
  expect_identical(w$Effect_Unit[w$Predictor == "age"], "per year")
  expect_equal(w$Effect[w$Predictor == "final_comment_any"], -0.19)
})

dl <- function(b, se) {
  w <- 1 / se^2; fe <- sum(w * b) / sum(w)
  tau2 <- max(0, (sum(w * (b - fe)^2) - (length(b) - 1)) / (sum(w) - sum(w^2) / sum(w)))
  ws <- 1 / (se^2 + tau2)
  c(mu = sum(ws * b) / sum(ws), se = sqrt(1 / sum(ws)), tau = sqrt(tau2))
}

test_that("published evidence uses random-effects pooling", {
  w <- nr_weights[nr_weights$Outcome == "no_complete", ]
  # Female: F&H ANES and GSS, Rosche (log 0.965), Kostadintcheva (-male).
  b <- c(0.16, 0.17, log(0.965), -0.001); se <- c(0.13, 0.15, 0.028 / 0.965, 0.033)
  r <- dl(b, se)
  f <- w[w$Predictor == "female", ]
  expect_equal(f$Effect, unname(r["mu"]))
  expect_equal(f$Standard_Error, unname(r["se"]))
  expect_equal(f$Prior_SD, sqrt(r[["se"]]^2 + r[["tau"]]^2))
  expect_match(f$Conversion, "DerSimonian-Laird")
  # Nonwhite: F&H, Kostadintcheva.
  b <- c(0.52, 0.09, 0.076); se <- c(0.16, 0.18, 0.053)
  expect_equal(w$Effect[w$Predictor == "nonwhite"], unname(dl(b, se)["mu"]))
  # Age: F&H, Rosche.
  b <- c(-0.01, -0.01, log(0.999)); se <- c(0.004, 0.006, 0.001 / 0.999)
  expect_equal(w$Effect[w$Predictor == "age"], unname(dl(b, se)["mu"]))
  # Removing a source leaves these predictors with two published estimates.
  for (pred in c("lives_alone", "n_children")) {
    b <- if (pred == "lives_alone") c(0.09, 0.44) else c(0.17, 0)
    se <- if (pred == "lives_alone") c(0.22, 0.18) else c(0.10, 0.13)
    row <- w[w$Predictor == pred, ]
    expect_equal(row$Effect, sum(b / se^2) / sum(1 / se^2))
    expect_equal(row$Standard_Error, sqrt(1 / sum(1 / se^2)))
    expect_equal(row$Prior_SD, row$Standard_Error)
    expect_match(row$Conversion, "inverse-variance; k = 2; tau = 0.0000", fixed = TRUE)
  }
  s <- w[w$Predictor == "survey_evaluation", ]
  expect_identical(s$Effect_Unit, "per SD")
  expect_identical(s$Family, "C")
  expect_lt(s$Effect, 0)
  expect_equal(s$Prior_SD, abs(s$Effect))
  expect_true(all(c("Rosche", "Kostadintcheva") %in% unlist(strsplit(s$Citation, "[ ,.]"))))
  expect_identical(nr_recipes$Default_Position[nr_recipes$Predictor == "survey_evaluation"], "completion_only")
  # No non-ASCII text in the shipped tables.
  txt <- unlist(lapply(nr_weights, function(x) if (is.character(x)) x))
  expect_false(any(grepl("[^ -~]", txt)))
})

test_that("every weight has a recipe and recipes are typed", {
  r <- nr_recipes
  expect_true(all(nr_weights$Predictor %in% r$Predictor))
  expect_false(anyDuplicated(r$Predictor) > 0)
  expect_true(all(r$Type %in% c("numeric", "binary", "ordinal", "categorical", "hour_band", "weekend")))
  expect_true(all(r$Transform %in% c("none", "log", "log1p")))
  expect_true(all(is.na(r$Default_Position) | r$Default_Position %in% c("entry", "completion_only")))
  expect_identical(r$Default_Position[r$Predictor == "log_duration"], "completion_only")
})
