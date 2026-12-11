# Question-to-block map shaped like surveyBurden::parse_qsf() output
panel_qmap <- function() {
  tibble::tibble(question_id = sprintf("QID%d", 1:13),
                 block_name = c("Consent", "B1", "B1", "B2", "B2", "B2", "B3", "B3", "B4", "B4",
                                "B5", "B5", "B5"))
}

test_that("export columns map to QSF blocks through their ImportIds", {
  dict <- tibble::tibble(Column = c("Age", "1_Age", "Gender_TEXT", "Edu_1", "Device", "Odd"),
                         Import_Id = c("QID4", "1_QID4", "QID5_TEXT", "QID6_1", "Device", NA))
  pos <- nonResponder:::qsf_positions(dict, panel_qmap())
  expect_identical(unname(pos[c("Age", "1_Age", "Gender_TEXT", "Edu_1")]), rep("B2", 4))
  expect_true(is.na(pos[["Device"]]))
  expect_true(is.na(pos[["Odd"]]))
})

test_that("nr_map takes positions from the QSF when there is no block map", {
  a <- panel_map()
  b <- panel_map(blocks = NULL, qsf = panel_qmap())
  keep <- c("age", "female", "low_education", "further_involvement")
  expect_identical(b$map$Position[match(keep, b$map$Predictor)],
                   a$map$Position[match(keep, a$map$Predictor)])
  expect_identical(b$map$Position[b$map$Predictor == "further_involvement"], "B5")
})

test_that("an explicit position overrides the QSF", {
  w <- suppressMessages(nr_map(panel_wave(), age = nr_col("Age", position = "B1"), qsf = panel_qmap()))
  expect_identical(w$map$Position[w$map$Predictor == "age"], "B1")
})

test_that("a mapped question missing from the QSF is an error naming the column", {
  q <- panel_qmap()[panel_qmap()$question_id != "QID4", ]
  expect_error(suppressMessages(nr_map(panel_wave(), age = "Age", qsf = q)), "Age")
})

test_that("a QSF path is read with surveyBurden::parse_qsf", {
  skip_if_not_installed("surveyBurden")
  f <- system.file("extdata", "demo_travel_survey.qsf", package = "surveyBurden")
  skip_if(!nzchar(f))
  qm <- nonResponder:::qsf_question_map(f)
  expect_true(all(c("question_id", "block_name") %in% names(qm)))
  expect_gt(nrow(qm), 0)
})
