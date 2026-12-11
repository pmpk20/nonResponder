test_that("nr_predict returns the spec columns with means equal to the rate", {
  w <- panel_map()
  pr <- nr_predict(w, 0.45, rate_source = "own judgement: test")
  t <- pr$table
  expect_identical(names(t), c("ID", "Response_Id", "Panel", "Probability_Of_Not_Responding_Next_Wave",
    "Rank_1_Is_Most_Likely_To_Respond", "Percentile", "Probability_Prior",
    "Probability_Breakoff_Transfer", "Rank_Difference_Prior_Vs_Breakoff", "Probability_At_Rate_Low",
    "Probability_At_Rate_High", "Contribution_Demographic", "Contribution_Paradata",
    "Contribution_Commitment", "Contribution_Burden", "Rate_Used", "Rate_Source",
    "Outcome_Definition", "Mix_Weight", "Score_Basis"))
  expect_equal(nrow(t), sum(w$persons$Score))
  for (v in c("Probability_Of_Not_Responding_Next_Wave", "Probability_Prior", "Probability_Breakoff_Transfer")) {
    expect_equal(mean(t[[v]]), 0.45, tolerance = 1e-6)
  }
  expect_equal(t$Probability_Of_Not_Responding_Next_Wave,
               0.5 * t$Probability_Breakoff_Transfer + 0.5 * t$Probability_Prior)
  expect_identical(t$Rank_1_Is_Most_Likely_To_Respond[1], 1L)
  expect_equal(t$Probability_Of_Not_Responding_Next_Wave[1], min(t$Probability_Of_Not_Responding_Next_Wave))
  expect_true(all(t$Percentile >= 0 & t$Percentile <= 100))
  expect_true(all(is.na(t$Probability_At_Rate_Low)))
  expect_true(all(t$Outcome_Definition == "no_complete" & t$Mix_Weight == 0.5))
  expect_equal(t$Contribution_Demographic + t$Contribution_Paradata + t$Contribution_Commitment +
                 t$Contribution_Burden,
               pr$prior$eta[match(t$Response_Id, pr$prior$ids$Response_Id)], tolerance = 1e-10)
})

test_that("rate scenarios use the benchmark range", {
  r <- nr_rate(0.45, "own judgement: test", low = 0.35, high = 0.55)
  t <- nr_predict(panel_map(), r)$table
  expect_equal(mean(t$Probability_At_Rate_Low), 0.35, tolerance = 1e-6)
  expect_equal(mean(t$Probability_At_Rate_High), 0.55, tolerance = 1e-6)
})

test_that("rate is never silent", {
  w <- panel_map()
  expect_error(nr_predict(w), "rate")
  expect_error(nr_predict(w, 0.45), "rate_source")
  expect_error(nr_predict(w, nr_rate(0.45, "x", outcome = "no_record")), "outcome")
  expect_error(nr_predict(w, 0.45, rate_source = "x", mix = 2), "mix")
})

test_that("without periods the output is prior-only with the reason", {
  pr <- panel_pred(0.45, blocks = NULL)
  t <- pr$table
  expect_true(all(is.na(t$Probability_Breakoff_Transfer)))
  expect_equal(t$Probability_Of_Not_Responding_Next_Wave, t$Probability_Prior)
  expect_true(all(t$Mix_Weight == 0))
  expect_match(t$Score_Basis[1], "^prior only: no block map")
})

test_that("a small wave with few break-offs still scores every completer", {
  w <- panel_map()
  bo <- which(w$persons$Status == "breakoff")
  w$persons <- w$persons[-bo[-(1:3)], ]
  pr <- nr_predict(w, 0.3, rate_source = "test")
  expect_equal(nrow(pr$table), sum(w$persons$Score))
  expect_match(pr$table$Score_Basis[1], "only 3 break-off")
})

test_that("mix = 0 is the prior score and print works", {
  pr <- nr_predict(panel_map(), 0.45, rate_source = "test", mix = 0)
  expect_equal(pr$table$Probability_Of_Not_Responding_Next_Wave, pr$table$Probability_Prior)
  expect_output(print(pr), "0.450")
})

test_that("outcome no_record works end to end with a matching rate", {
  r <- nr_rate(0.45, "own judgement: test", outcome = "no_record", low = 0.35, high = 0.55)
  t <- nr_predict(panel_map(), r, outcome = "no_record")$table
  expect_true(all(t$Outcome_Definition == "no_record"))
  expect_equal(mean(t$Probability_Of_Not_Responding_Next_Wave), 0.45, tolerance = 1e-6)
  expect_equal(mean(t$Probability_At_Rate_High), 0.55, tolerance = 1e-6)
})
