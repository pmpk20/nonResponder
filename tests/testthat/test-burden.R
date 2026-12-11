exposure_from_blocks <- function(w, pts = 10) {
  rs <- nonResponder:::risk_sets(w)
  P <- w$persons
  last <- as.integer(tapply(rs$pp$Period, rs$pp$Row, max))
  n <- nrow(P); k <- rep(1:5, n); i <- rep(seq_len(n), each = 5)
  bo <- P$Status[i] == "breakoff"
  seen <- k <= last[i] | !bo
  tibble::tibble(response_id = P$Response_Id[i], block_id = paste0("BL_", k),
                 block_name = paste0("B", k), flow_order = k,
                 outcome = ifelse(bo, "breakoff", "complete"),
                 routed_in = ifelse(seen, TRUE, NA), displayed = ifelse(seen, TRUE, NA),
                 iterations = NA_integer_, points = ifelse(seen, pts, NA_real_),
                 exit_block = bo & k == last[i], design_points = pts)
}

test_that("exposure supplied directly gives the block-map risk sets plus burden so far", {
  w <- panel_map()
  rs1 <- nonResponder:::risk_sets(w)
  w2 <- nr_add_burden(w, exposure = exposure_from_blocks(w))
  rs2 <- nonResponder:::risk_sets(w2)
  expect_identical(rs2$source, "surveyBurden")
  expect_equal(rs2$pp$Row, rs1$pp$Row)
  expect_equal(rs2$pp$Period, rs1$pp$Period)
  expect_equal(rs2$pp$Event, rs1$pp$Event)
  expect_equal(rs2$pp$Points_Before, 10 * (rs2$pp$Period - 1))
  expect_true(rs2$burden)
  done <- w2$persons$Status == "complete"
  expect_true(all(w2$persons$realised_burden[done] == 50))
  expect_true("realised_burden" %in% w2$map$Predictor)
})

test_that("internal person-period matches surveyBurden", {
  skip_if_not_installed("surveyBurden", "0.2.0")
  skip_if_not("respondent_burden" %in% getNamespaceExports("surveyBurden"))
  qsf <- system.file("extdata", "demo_travel_survey.qsf", package = "surveyBurden")
  resp <- data.frame(ResponseId = c("R_1", "R_2"), Finished = c(1, 0),
                     QID2 = c("1", "1"), QID3 = c("1", "1"), QID4 = c("2", "3"),
                     QID6 = c("1", "4"), QID9 = c("1", NA), QID26 = c("1", NA))
  ex <- suppressMessages(surveyBurden::respondent_burden(qsf, resp, by = "block"))
  a <- surveyBurden::exposure_person_period(ex)
  b <- nonResponder:::person_period(ex)
  expect_equal(b$response_id, a$response_id)
  expect_equal(b$flow_order, a$flow_order)
  expect_equal(b$points_before, a$points_before)
  expect_equal(b$event, a$event)
})

test_that("nr_add_burden runs surveyBurden on the raw responses", {
  skip_if_not_installed("surveyBurden", "0.2.0")
  skip_if_not("respondent_burden" %in% getNamespaceExports("surveyBurden"))
  qsf <- system.file("extdata", "demo_travel_survey.qsf", package = "surveyBurden")
  resp <- data.frame(ResponseId = c("R_1", "R_2", "R_3"), Finished = c(1, 0, 1),
                     QID2 = c("1", "1", "2"), QID3 = c("1", "1", NA), QID4 = c("2", "3", NA),
                     QID6 = c("1", "4", NA), QID9 = c("2", NA, NA), QID10 = c("1", NA, NA),
                     `1_QID11` = c("2", NA, NA), QID19_1 = c("3", NA, NA), QID22 = c("3", NA, NA),
                     QID26 = c("1", NA, NA), check.names = FALSE)
  w <- nr_status(nr_read_qualtrics(resp, id = "ResponseId"), consent = "QID2")
  w <- suppressMessages(nr_add_burden(w, qsf = qsf))
  expect_s3_class(w$exposure, "tbl_df")
  expect_setequal(unique(w$person_period$Response_Id), c("R_1", "R_2", "R_3"))
  expect_gt(w$burden$realised_burden[w$burden$Response_Id == "R_1"], 0)
})

test_that("without surveyBurden nr_add_burden errors with an install hint", {
  local_mocked_bindings(has_surveyburden = function() FALSE)
  expect_error(nr_add_burden(panel_wave(), qsf = "survey.qsf"), "surveyBurden")
  expect_error(nr_add_burden(panel_wave()), "qsf")
})

test_that("an exposure table with missing columns is an error", {
  expect_error(nr_add_burden(panel_wave(), exposure = data.frame(response_id = "R_1")), "routed_in")
})

test_that("a legacy exposure table with shown_points gives the same result as points", {
  w <- panel_map()
  ex <- exposure_from_blocks(w)
  a <- nr_add_burden(w, exposure = ex)
  names(ex)[names(ex) == "points"] <- "shown_points"
  b <- nr_add_burden(w, exposure = ex)
  expect_equal(b$person_period, a$person_period)
  expect_equal(b$burden, a$burden)
})

# demo survey: QID2 is consent; declining (2) ends the survey (an EndSurvey
# flow element), and Qualtrics records that response as finished.
demo_resp <- function() {
  data.frame(ResponseId = c("R_1", "R_2", "R_3"), Finished = c(1, 0, 1),
             QID2 = c("1", "1", "2"), QID3 = c("1", "1", NA), QID4 = c("2", "3", NA),
             QID6 = c("1", "4", NA), QID9 = c("2", NA, NA), QID10 = c("1", NA, NA),
             `1_QID11` = c("2", NA, NA), QID19_1 = c("3", NA, NA), QID22 = c("3", NA, NA),
             QID26 = c("1", NA, NA), check.names = FALSE)
}
demo_qsf <- function() system.file("extdata", "demo_travel_survey.qsf", package = "surveyBurden")
skip_no_rb <- function() {
  skip_if_not_installed("surveyBurden", "0.2.0")
  skip_if_not("respondent_burden" %in% getNamespaceExports("surveyBurden"))
}

test_that("screen-outs come from the QSF when nr_add_burden runs before nr_status", {
  skip_no_rb()
  w <- nr_read_qualtrics(demo_resp(), id = "ResponseId")
  w <- suppressMessages(nr_add_burden(w, qsf = demo_qsf()))
  expect_no_warning(w <- suppressMessages(nr_status(w)))
  expect_identical(w$status$Status, c("complete", "breakoff", "screen_out"))
})

test_that("nr_add_burden after nr_status reclassifies QSF screen-outs, with no warning", {
  skip_no_rb()
  w <- nr_read_qualtrics(demo_resp(), id = "ResponseId")
  expect_no_warning(w <- suppressMessages(nr_status(w)))
  expect_identical(w$status$Status[3], "complete")
  w <- suppressMessages(nr_add_burden(w, qsf = demo_qsf()))
  expect_identical(w$status$Status, c("complete", "breakoff", "screen_out"))
  expect_identical(w$status_args$screen_out_source, "qsf")
})

test_that("a non-consenter the flow ends early is no_consent, not screen_out", {
  skip_no_rb()
  w <- nr_read_qualtrics(demo_resp(), id = "ResponseId")
  w <- suppressMessages(nr_add_burden(w, qsf = demo_qsf()))
  w <- suppressMessages(nr_status(w, consent = "QID2"))
  expect_identical(w$status$Status, c("complete", "breakoff", "no_consent"))
})

test_that("QSF screen-outs from an exposure table are used, and no screen-outs still counts as known", {
  w <- suppressMessages(nr_status(nr_read_qualtrics(panel_file(), id = "ID"), consent = "Consent"))
  ex <- exposure_from_blocks(panel_map())
  done <- w$status$Response_Id[w$status$Status == "complete"][1:3]
  ex$outcome[ex$response_id %in% done] <- "screen_out"
  w2 <- suppressMessages(nr_add_burden(w, exposure = ex))
  expect_identical(w2$status$Status[match(done, w2$status$Response_Id)], rep("screen_out", 3))
  expect_identical(sum(w2$status$Status == "complete"), sum(w$status$Status == "complete") - 3L)
  w3 <- suppressMessages(nr_add_burden(w, exposure = exposure_from_blocks(panel_map())))
  expect_identical(w3$status_args$screen_out_source, "qsf")
})

test_that("reclassifying after nr_map is an error asking to re-run nr_map", {
  w <- suppressMessages(nr_status(nr_read_qualtrics(panel_file(), id = "ID"), consent = "Consent"))
  w <- suppressWarnings(panel_map(w))
  ex <- exposure_from_blocks(w)
  done <- w$persons$Response_Id[w$persons$Status == "complete"][1:3]
  ex$outcome[ex$response_id %in% done] <- "screen_out"
  expect_error(nr_add_burden(w, exposure = ex), "nr_map")
})

test_that("the reclassification message gives the changed counts, not the whole status table again", {
  w <- suppressMessages(nr_status(nr_read_qualtrics(panel_file(), id = "ID"), consent = "Consent"))
  ex <- exposure_from_blocks(panel_map())
  done <- w$status$Response_Id[w$status$Status == "complete"][1:3]
  ex$outcome[ex$response_id %in% done] <- "screen_out"
  msgs <- testthat::capture_messages(nr_add_burden(w, exposure = ex))
  txt <- paste(msgs, collapse = " ")
  expect_match(txt, "3")
  expect_match(txt, "complete")
  expect_no_match(txt, "preview")
})
