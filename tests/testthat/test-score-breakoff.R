truth <- function() {
  t <- utils::read.csv(panel_file("nr_example_panel_truth.csv"))
  stats::setNames(t$Value, t$Parameter)
}

test_that("the hazard recovers the simulated coefficients (known answer)", {
  s <- nr_score_breakoff(panel_map())
  expect_identical(s$status, "ok")
  tr <- truth()
  co <- s$coefficients
  chk <- c("device: mobile" = "mobile", "panel: B" = "panel_B", "panel: C" = "panel_C",
           "age" = "age", "low_education" = "low_education")
  for (t in names(chk)) {
    est <- co$Estimate[co$Term == t]
    se <- co$Std_Error[co$Term == t]
    expect_length(est, 1)
    expect_lt(abs(est - tr[[chk[[t]]]]), 4 * se)
  }
  expect_equal(co$Enters_After_Period[co$Term == "age"], 2)
  expect_equal(co$Enters_After_Period[co$Term == "device: mobile"], 0)
  expect_false(any(grepl("log_duration|further_involvement|education_1to5", co$Term)))
  expect_true(all(c("log_duration", "further_involvement") %in% s$dropped$Term))
  expect_equal(length(s$eta), sum(panel_map()$persons$Score))
  expect_true(all(s$periods$Weight == 1))
})

test_that("answers after a period never change that period's covariates (leakage rule)", {
  w <- panel_map()
  rs <- nonResponder:::risk_sets(w)
  d1 <- nonResponder:::breakoff_design(w, rs)
  last <- as.integer(tapply(rs$pp$Period, rs$pp$Row, max))
  early <- which(last <= 2)
  w2 <- w
  w2$persons$age[early] <- 99
  w2$persons$low_education[early] <- 1
  d2 <- nonResponder:::breakoff_design(w2, rs)
  expect_identical(d1$rows, d2$rows)
  expect_true(all(d1$rows[rs$pp$Period <= 2, c("age", "low_education")] == 0))
  expect_true(all(d1$rows[rs$pp$Period > 2, "age"] != 0))
})

test_that("person score is 1 - prod (1 - h)^w at the fitted coefficients", {
  w <- panel_map()
  s <- nr_score_breakoff(w)
  co <- stats::setNames(s$coefficients$Estimate, s$coefficients$Term)
  P <- w$persons[w$persons$Score, ]
  i <- which(!is.na(P$female) & !is.na(P$low_education))[1]   # no missing indicators in play
  e <- co[["age"]] * P$age[i] + co[["low_education"]] * P$low_education[i] +
    (if (P$panel[i] == "B") co[["panel: B"]] else if (P$panel[i] == "C") co[["panel: C"]] else 0) +
    (if (P$device[i] == "mobile") co[["device: mobile"]] else 0) +
    (if ("device: tablet" %in% names(co) && P$device[i] == "tablet") co[["device: tablet"]] else 0)
  entry <- e - co[["age"]] * P$age[i] - co[["low_education"]] * P$low_education[i]
  fem <- if ("female" %in% names(co)) co[["female"]] * P$female[i] else 0
  h <- vapply(1:5, function(k) {
    a <- co[[paste("Period group", s$periods$Group[k])]]
    stats::plogis(a + (if (k > 2) e + fem else entry))
  }, 0)
  expect_equal(s$probability[i], 1 - prod(1 - h), tolerance = 1e-10)
})

test_that("fallbacks record their reason", {
  s <- nr_score_breakoff(panel_map(blocks = NULL))
  expect_identical(s$status, "fallback")
  expect_match(s$reason, "block map")
  w <- panel_map()
  bo <- which(w$persons$Status == "breakoff")
  w$persons <- w$persons[-bo[-(1:5)], ]
  s <- nr_score_breakoff(w)
  expect_identical(s$status, "fallback")
  expect_match(s$reason, "only 5 break-off")
})

test_that("separation gives a fallback", {
  w <- panel_map()
  rs <- nonResponder:::risk_sets(w)
  last <- as.integer(tapply(rs$pp$Period, rs$pp$Row, max))
  w$persons$flag <- as.numeric(last == 1 & w$persons$Status == "breakoff")
  w$map <- rbind(w$map, tibble::tibble(Predictor = "flag", Column = "x", Type = "binary",
    Transform = "none", Winsorise = FALSE, Position = "entry", Scores = "breakoff",
    Weighted = FALSE, N_Missing_Scored = 0L))
  s <- nr_score_breakoff(w)
  expect_identical(s$status, "fallback")
  expect_match(s$reason, "separation|converge")
})

test_that("complexity control drops block-measured terms first and keeps panel", {
  s <- nr_score_breakoff(panel_map(), min_events_per_parameter = 100)
  expect_identical(s$status, "ok")
  gone <- s$dropped$Term[grepl("events per parameter", s$dropped$Reason)]
  expect_true(all(c("age", "low_education") %in% gone))
  expect_identical(match("low_education", gone) < match("age", gone), TRUE)
  expect_true(any(grepl("^panel", s$coefficients$Term)))
})

test_that("a position that is not a period gives a prior-only fallback with a warning", {
  w <- panel_map()
  w$map$Position[w$map$Predictor == "age"] <- "Block Two"
  expect_warning(s <- nr_score_breakoff(w), "not a period")
  expect_identical(s$status, "fallback")
  expect_match(s$reason, "Block Two")
  expect_match(s$reason, "B1")
  pr <- suppressWarnings(nr_predict(w, nr_rate(0.45, "own judgement: test")))
  expect_true(all(is.na(pr$table$Probability_Breakoff_Transfer)))
  expect_match(pr$table$Score_Basis[1], "prior only:.*Block Two")
  w$map$Position[w$map$Predictor == "age"] <- "B2  "
  expect_identical(nr_score_breakoff(w)$status, "ok")
})

test_that("exposure quality above 5% of break-offs warns but computes", {
  w <- panel_map()
  w$person_period <- NULL
  rs <- nonResponder:::risk_sets(w)
  bo <- w$persons$Response_Id[w$persons$Status == "breakoff"]
  w$person_period <- tibble::tibble(
    Response_Id = w$persons$Response_Id[rs$pp$Row], Block_Name = paste0("B", rs$pp$Period),
    Flow_Order = rs$pp$Period, Points_Before = 10 * (rs$pp$Period - 1))
  w$exposure_quality <- list(n_unresolved_loops = 50, n_unresolved_branches = 0,
                             n_routing_conflicts = 0, affected = bo[1:50])
  expect_warning(s <- nr_score_breakoff(w), "5%")
  expect_identical(s$status, "ok")
  expect_true(any(grepl("Burden so far", s$coefficients$Term)))
})

test_that("an indicator with few events at x = 0 is pooled with the reference", {
  w <- panel_map()
  bo <- which(w$persons$Status == "breakoff")
  w$persons$common <- 1
  w$persons$common[bo[1:3]] <- 0                       # only 3 events at x = 0
  w$persons$common[which(w$persons$Status == "complete")[1:50]] <- 0
  w$map <- rbind(w$map, tibble::tibble(Predictor = "common", Column = "x", Type = "binary",
    Transform = "none", Winsorise = FALSE, Position = "entry", Scores = "breakoff",
    Weighted = FALSE, N_Missing_Scored = 0L))
  d <- nonResponder:::breakoff_design(w, nonResponder:::risk_sets(w))
  expect_false("common" %in% colnames(d$rows))
  expect_match(d$pooled$Reason[d$pooled$Term == "common"], "fewer than 10 events")
})

test_that("a starter with no surveyBurden period gives a prior-only fallback with a warning", {
  w <- panel_map()
  rs <- nonResponder:::risk_sets(w)
  w$person_period <- tibble::tibble(
    Response_Id = w$persons$Response_Id[rs$pp$Row], Block_Name = paste0("B", rs$pp$Period),
    Flow_Order = rs$pp$Period, Points_Before = 10 * (rs$pp$Period - 1))
  gone <- w$persons$Response_Id[1]
  w$person_period <- w$person_period[w$person_period$Response_Id != gone, ]
  expect_warning(s <- nr_score_breakoff(w), "no period at risk")
  expect_identical(s$status, "fallback")
  expect_match(s$reason, "no period at risk")
  pr <- suppressWarnings(nr_predict(w, nr_rate(0.45, "own judgement: test")))
  expect_match(pr$table$Score_Basis[1], "prior only:.*no period at risk")
})

test_that("unresolved branches alone inform rather than warn", {
  w <- panel_map()
  w$person_period <- NULL
  rs <- nonResponder:::risk_sets(w)
  bo <- w$persons$Response_Id[w$persons$Status == "breakoff"]
  w$person_period <- tibble::tibble(
    Response_Id = w$persons$Response_Id[rs$pp$Row], Block_Name = paste0("B", rs$pp$Period),
    Flow_Order = rs$pp$Period, Points_Before = 10 * (rs$pp$Period - 1))
  w$exposure_quality <- list(n_unresolved_loops = 0, n_unresolved_branches = 50,
                             n_routing_conflicts = 0, affected = bo[1:50], serious = character(0))
  expect_no_warning(expect_message(s <- nr_score_breakoff(w), "quota"))
  expect_identical(s$status, "ok")
})
