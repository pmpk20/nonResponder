test_that("metrics match hand computations", {
  y <- c(0, 0, 1, 1); p <- c(0.1, 0.4, 0.35, 0.8)
  expect_equal(nonResponder:::auc(y, p), 0.75)
  expect_equal(nonResponder:::within_c(c(0, 1, 0, 1), c(0.2, 0.1, 0.3, 0.9), c("a", "a", "b", "b")), 0.5)
  expect_identical(nonResponder:::decile10(1:20), rep(1:10, each = 2))
})

test_that("nr_evaluate scores every score against simulated next-wave outcomes", {
  pr <- panel_pred()
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  ev <- ev0(pr, out, group = "Panel")
  m <- ev$metrics
  expect_identical(m$Score, c("Mix", "Prior", "Breakoff_Transfer"))
  y <- out$Did_Not_Respond[match(pr$table$ID, out$ID)]
  expect_equal(m$Observed_Rate[1], mean(y))
  expect_equal(m$Brier[2], mean((y - pr$table$Probability_Prior)^2))
  expect_equal(m$Brier_Constant_Assumed[1], mean((y - 0.4)^2))
  expect_gt(m$AUC[m$Score == "Prior"], 0.52)        # outcomes were simulated from literature-sized weights
  expect_false(anyNA(m$Within_Group_C))
  expect_equal(nrow(ev$deciles), 30)
  expect_output(print(ev), "AUC")
})

test_that("nr_evaluate errors clearly", {
  pr <- panel_pred(blocks = NULL)
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  expect_error(ev0(pr, out[-1, ]), "no outcome")
  out2 <- out; out2$Did_Not_Respond[1] <- 2L
  expect_error(ev0(pr, out2), "0 or 1")
  expect_error(ev0(pr, out, outcome_col = "Nope"), "Nope")
  expect_identical(ev0(pr, out)$metrics$Score, c("Mix", "Prior"))
})

test_that("nr_evaluate leaves out flagged ineligible participants", {
  pr <- panel_pred()
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  ids <- pr$table$ID[1:5]
  out$Ineligible <- out$ID %in% ids
  out$Did_Not_Respond[out$Ineligible] <- NA
  # Without the flag, missing outcomes still abort, with a pointer to the argument.
  expect_error(ev0(pr, out), "ineligible")
  expect_message(ev <- ev0(pr, out, group = "Panel", ineligible = "Ineligible"), "Left out 5")
  keep <- !pr$table$ID %in% ids
  y <- out$Did_Not_Respond[match(pr$table$ID[keep], out$ID)]
  expect_identical(ev$excluded, 5L)
  expect_equal(ev$metrics$N[1], sum(keep))
  expect_equal(ev$metrics$Observed_Rate[1], mean(y))
  expect_equal(ev$metrics$Brier[2], mean((y - pr$table$Probability_Prior[keep])^2))
  expect_false(anyNA(ev$metrics$Within_Group_C))
  # 0/1 flags work; ineligible people with an outcome are still left out.
  out2 <- out; out2$Did_Not_Respond[out2$Ineligible] <- 1L; out2$Ineligible <- as.integer(out2$Ineligible)
  expect_equal(suppressMessages(ev0(pr, out2, ineligible = "Ineligible"))$metrics$N[1], sum(keep))
  # No one flagged: same as no argument, nothing excluded.
  out3 <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  out3$Ineligible <- FALSE
  expect_equal(ev0(pr, out3, ineligible = "Ineligible")$metrics, ev0(pr, out3)$metrics)
  expect_identical(ev0(pr, out3)$excluded, 0L)
  # Bad flags.
  expect_error(ev0(pr, out, ineligible = "Nope"), "Nope")
  out4 <- out; out4$Ineligible[1] <- NA
  expect_error(ev0(pr, out4, ineligible = "Ineligible"), "no missing")
  out5 <- out; out5$Ineligible <- TRUE
  expect_error(ev0(pr, out5, ineligible = "Ineligible"), "No predicted participant is left")
})

test_that("nr_evaluate warns when issued status is missing and scores only issued people", {
  pr <- panel_pred()
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  rlang::reset_warning_verbosity("nr_issued_unknown")
  expect_warning(nr_evaluate(pr, out), class = "nr_issued_unknown")
  ids <- pr$table$ID
  out$Issued <- TRUE
  out$Issued[out$ID %in% ids[1:4]] <- FALSE        # never invited
  out$Issued[out$ID %in% ids[5:10]] <- NA          # invitation status unknown (e.g. not linked)
  out$Did_Not_Respond[out$ID %in% ids[1:10]] <- 1L # their "no record" is not nonresponse
  expect_no_warning(expect_message(ev <- nr_evaluate(pr, out, issued = "Issued"),
                                   "Left out 10 participants: 4 not issued, 6 issued unknown"))
  expect_identical(ev$exclusions$N, c(0L, 4L, 6L))
  expect_identical(ev$excluded, 10L)
  keep <- !ids %in% ids[1:10]
  y <- out$Did_Not_Respond[match(ids[keep], out$ID)]
  expect_equal(ev$metrics$N[1], sum(keep))
  expect_equal(ev$metrics$Brier[2], mean((y - pr$table$Probability_Prior[keep])^2))
  # 0/1 coding, blanks as unknown; ineligible counted before issued.
  out2 <- out; out2$Issued <- ifelse(is.na(out$Issued), "", ifelse(out$Issued, "1", "0"))
  out2$Inel <- out2$ID %in% ids[1:2]
  ev2 <- suppressMessages(nr_evaluate(pr, out2, issued = "Issued", ineligible = "Inel"))
  expect_identical(ev2$exclusions$N, c(2L, 2L, 6L))
  expect_equal(ev2$metrics, ev$metrics)
  out3 <- out; out3$Issued <- "maybe"
  expect_error(nr_evaluate(pr, out3, issued = "Issued"), "TRUE/FALSE")
  expect_error(nr_evaluate(pr, out, issued = "Nope"), "Nope")
  out4 <- out; out4$Issued <- FALSE
  expect_error(nr_evaluate(pr, out4, issued = "Issued"), "No predicted participant is left")
})

test_that("nr_evaluate reports fifths, components and predictor directions", {
  pr <- panel_pred()
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  ev <- ev0(pr, out)
  y <- out$Did_Not_Respond[match(pr$table$ID, out$ID)]
  f <- ev$fifths[ev$fifths$Score == "Prior", ]
  expect_equal(sum(f$N), length(y))
  expect_equal(sum(f$Observed_Rate * f$N) / sum(f$N), mean(y))
  expect_true(all(diff(f$Mean_Predicted) > 0))
  expect_setequal(ev$components$Component, c("Demographic", "Paradata", "Commitment", "Burden"))
  expect_equal(ev$components$AUC[ev$components$Component == "Demographic"],
               nonResponder:::auc(y, pr$table$Contribution_Demographic))
  d <- ev$predictors
  expect_setequal(d$Predictor, pr$prior$terms$Predictor)
  z_age <- pr$prior$z[match(pr$table$Response_Id, pr$prior$ids$Response_Id), "age"]
  expect_equal(d$AUC_Alone[d$Predictor == "age"], nonResponder:::auc(y, z_age))
  expect_identical(d$Assumed_Sign[d$Predictor == "log_duration"], 0L)   # paradata: learned, not assumed
  expect_true(d$Agrees[d$Predictor == "log_duration"])
  # A prediction rebuilt from a CSV has no prior object: no predictor table, the rest still works.
  pr2 <- structure(list(table = pr$table, outcome = "no_complete"), class = "nr_prediction")
  expect_null(ev0(pr2, out)$predictors)
})

test_that("nr_evaluate scores the start and completion stages separately", {
  pr <- panel_pred()
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  set.seed(1)
  out$Started <- ifelse(out$Did_Not_Respond == 0, 1L, stats::rbinom(nrow(out), 1, 0.4))
  ev <- ev0(pr, out, started = "Started")
  s <- ev$stages[ev$stages$Score == "Prior", ]
  y <- out$Did_Not_Respond[match(pr$table$ID, out$ID)]
  st <- out$Started[match(pr$table$ID, out$ID)]
  expect_identical(s$Stage, c("not_started", "not_completed_given_started"))
  expect_equal(s$N, c(length(y), sum(st == 1)))
  expect_equal(s$Observed_Rate, c(mean(st == 0), mean(y[st == 1])))
  expect_equal(s$AUC[1], nonResponder:::auc(1 - st, pr$table$Probability_Prior))
  expect_equal(s$AUC[2], nonResponder:::auc(y[st == 1], pr$table$Probability_Prior[st == 1]))
  bad <- out; bad$Started[bad$Did_Not_Respond == 0][1] <- 0L
  expect_error(ev0(pr, bad, started = "Started"), "did not start but")
  expect_error(ev0(pr, out, started = "Nope"), "Nope")
})

test_that("nr_evaluate calibrates by subgroup cross-classification", {
  pr <- panel_pred()
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = c("character", "integer"))
  r <- utils::read.csv(panel_file(), colClasses = "character")
  out$Gender <- r$Gender[match(out$ID, r$ID)]
  out$Panel <- pr$table$Panel[match(out$ID, pr$table$ID)]
  ev <- ev0(pr, out, subgroups = c("Gender", "Panel"))
  sg <- ev$subgroup_calibration[ev$subgroup_calibration$Score == "Prior", ]
  expect_equal(sum(sg$N), nrow(pr$table))
  expect_true(all(grepl(" x ", sg$Subgroup)))
  k <- sg$Subgroup[which.max(sg$N)]
  parts <- strsplit(k, " x ", fixed = TRUE)[[1]]
  g <- out$Gender[match(pr$table$ID, out$ID)]; g[is.na(g) | !nzchar(g)] <- "(missing)"
  i <- g == parts[1] & pr$table$Panel == parts[2]
  y <- out$Did_Not_Respond[match(pr$table$ID, out$ID)]
  expect_equal(sg$Difference[which.max(sg$N)], mean(y[i]) - mean(pr$table$Probability_Prior[i]))
  expect_identical(attr(ev$subgroup_calibration, "by"), "Gender x Panel")
})
