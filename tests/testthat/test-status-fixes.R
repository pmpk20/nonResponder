ex <- function(f = "nr_example_qualtrics.csv") system.file("extdata", f, package = "nonResponder")
w0 <- function() nr_read_qualtrics(ex(), id = "ID")

test_that("choice-text consent that never matches consent_pass is an error listing values", {
  w <- w0()
  w$responses$Consent <- ifelse(w$responses$Consent == "1", "Yes", "No")
  expect_error(nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first"), "Yes")
  s <- nr_status(w, consent = "Consent", consent_pass = "Yes", screen_out = "Screened",
                 duplicates = "first")$status
  expect_equal(sum(s$Status == "complete"), 214)
})

test_that("choice-text screen-out values are recognised and unknown ones are an error", {
  w <- w0()
  w$responses$Screened <- ifelse(w$responses$Screened == "1", "Yes", "No")
  s <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first")$status
  expect_equal(sum(s$Status == "screen_out"), 8)
  w$responses$Screened[1] <- "maybe"
  expect_error(nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first"), "maybe")
})

test_that("blank or missing participant IDs among completes are an error", {
  w <- w0()
  s0 <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first")$status
  comp <- which(s0$Status == "complete")
  w$responses$ID[comp[20:24]] <- ""
  expect_error(nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first"), "blank")
  w <- w0(); w$responses$ID[comp[20]] <- NA
  expect_error(nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first"), "blank")
})

test_that("duplicate ordering parses dates instead of sorting text", {
  w <- w0()
  s0 <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first")$status
  cc <- s0$Participant_Id[s0$Status == "complete"]
  dup <- cc[duplicated(cc)][1]
  rows <- which(w$responses$ID == dup & s0$Status == "complete")
  w$responses$RecordedDate[rows] <- c("10/1/2026 9:00", "9/30/2026 9:00")
  expect_error(nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first"),
               "date_format")
  s <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first",
                 date_format = "%m/%d/%Y %H:%M")$status
  kept <- s$Response_Id[s$Participant_Id == dup & s$Kept & s$Status == "complete"]
  expect_identical(kept, w$responses$ResponseId[rows[2]])
})

test_that("Qualtrics spam is excluded and Status is used when DistributionChannel is absent", {
  w <- w0()
  s0 <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first")$status
  comp <- which(s0$Status == "complete")
  w$responses$Status[comp[30]] <- "8"
  s <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first")$status
  expect_identical(s$Status[comp[30]], "spam")
  w <- w0()
  w$responses$Status <- ifelse(w$responses$DistributionChannel == "preview", "1",
                         ifelse(w$responses$DistributionChannel == "test", "2", "0"))
  w$responses$DistributionChannel <- NULL
  s <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first")$status
  expect_identical(s$Status, s0$Status)
})

test_that("without a QSF or screen_out column nr_map warns that screen-outs count as complete", {
  w <- w0()
  expect_no_warning(w <- suppressMessages(nr_status(w, consent = "Consent", duplicates = "first")))
  expect_identical(w$status_args$screen_out_source, "none")
  expect_warning(suppressMessages(nr_map(w, age = "Age")), class = "nr_screen_out_unknown")
  w2 <- suppressMessages(nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first"))
  expect_identical(w2$status_args$screen_out_source, "column")
  expect_no_warning(suppressMessages(nr_map(w2, age = "Age")))
})

test_that("screen_out = FALSE declares a survey without screen-outs", {
  w <- w0()
  w <- suppressMessages(nr_status(w, consent = "Consent", screen_out = FALSE, duplicates = "first"))
  expect_false(any(w$status$Status == "screen_out"))
  expect_identical(w$status_args$screen_out_source, "none_declared")
  expect_no_warning(suppressMessages(nr_map(w, age = "Age")))
  expect_error(nr_status(w, consent = "Consent", screen_out = TRUE), "screen_out")
})

test_that("a non-consenter who was also screened out is no_consent", {
  w <- w0()
  nc <- which(w$responses$Consent != "1")[1]
  w$responses$Screened[nc] <- "1"
  s <- suppressMessages(nr_status(w, consent = "Consent", screen_out = "Screened",
                                  duplicates = "first"))$status
  expect_identical(s$Status[nc], "no_consent")
})
