test_that("simulated panel export reads with the planted structure", {
  w <- panel_wave()
  expect_equal(nrow(w$responses), 3015)
  expect_equal(sum(w$status$Status == "preview"), 15)
  n_bo <- sum(w$status$Status == "breakoff")
  expect_gt(n_bo, 300)
  bo <- w$status$Status == "breakoff"
  expect_true(all(w$responses$Comment[bo] == "" & w$responses$Further[bo] == ""))
  expect_true(all(as.numeric(w$responses$Progress[bo]) %in% c(10, 30, 50, 70, 90)))
})

test_that("truth and outcome files are shipped", {
  truth <- utils::read.csv(panel_file("nr_example_panel_truth.csv"))
  expect_true(all(c("alpha_1", "mobile", "panel_B", "panel_C", "age", "low_education") %in% truth$Parameter))
  out <- utils::read.csv(panel_file("nr_example_panel_outcomes.csv"), colClasses = "character")
  w <- panel_wave()
  expect_setequal(out$ID, w$status$Participant_Id[w$status$Status == "complete"])
  expect_true(all(out$Did_Not_Respond %in% c("0", "1")))
})
