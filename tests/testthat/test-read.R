ex <- function(f = "nr_example_qualtrics.csv") system.file("extdata", f, package = "nonResponder")

test_that("current 3-row export is read with dictionary", {
  w <- nr_read_qualtrics(ex(), id = "ID")
  expect_s3_class(w, "nr_wave")
  expect_equal(nrow(w$responses), 300)
  expect_true("Duration (in seconds)" %in% names(w$responses))
  expect_equal(w$dictionary$Import_Id[w$dictionary$Column == "Consent"], "QID1")
  expect_match(w$dictionary$Label[w$dictionary$Column == "Consent"], "information sheet")
})

test_that("legacy 2-row export gives the same responses", {
  a <- nr_read_qualtrics(ex(), id = "ID")
  b <- nr_read_qualtrics(ex("nr_example_qualtrics_legacy.csv"), id = "ID")
  expect_equal(nrow(b$responses), 300)
  expect_identical(a$responses, b$responses)
  expect_true(all(is.na(b$dictionary$Import_Id)))
})

test_that("CRLF line endings and a BOM are handled", {
  txt <- readLines(ex(), encoding = "UTF-8")
  f <- withr::local_tempfile(fileext = ".csv")
  con <- file(f, "wb")
  writeBin(as.raw(c(0xEF, 0xBB, 0xBF)), con)
  writeBin(charToRaw(paste0(paste(txt, collapse = "\r\n"), "\r\n")), con)
  close(con)
  w <- nr_read_qualtrics(f, id = "ID")
  expect_equal(nrow(w$responses), 300)
  expect_identical(names(w$responses)[1], "StartDate")
})

test_that("a data frame (e.g. from qualtRics) is accepted", {
  df <- nr_read_qualtrics(ex(), id = "ID")$responses
  w <- nr_read_qualtrics(as.data.frame(df), id = "ID")
  expect_equal(nrow(w$responses), 300)
})

test_that("reader errors clearly", {
  f <- withr::local_tempfile(fileext = ".csv")
  writeLines(c("a,b", "1,2"), f)
  expect_error(nr_read_qualtrics(f, id = "a"), "Qualtrics")
  expect_error(nr_read_qualtrics(ex(), id = "Nope"), "Nope")
})

test_that("old exports spelling the ID column ResponseID are accepted", {
  txt <- readLines(ex("nr_example_qualtrics_legacy.csv"), encoding = "UTF-8")
  txt[1] <- sub("ResponseId", "ResponseID", txt[1], fixed = TRUE)
  f <- withr::local_tempfile(fileext = ".csv")
  writeLines(txt, f, useBytes = TRUE)
  expect_message(w <- nr_read_qualtrics(f, id = "ID"), "ResponseID")
  expect_identical(w$responses, nr_read_qualtrics(ex(), id = "ID")$responses)
  df <- nr_read_qualtrics(ex(), id = "ID")$responses
  names(df)[names(df) == "ResponseId"] <- "ResponseID"
  expect_message(w2 <- nr_read_qualtrics(df, id = "ID"), "ResponseID")
  expect_true("ResponseId" %in% names(w2$responses))
})

test_that("CRLF rows with a bare LF inside a quoted question text are read", {
  # Excel writes CRLF between rows but keeps a bare LF inside a quoted cell.
  s <- readChar(ex(), file.size(ex()), useBytes = TRUE)
  s <- gsub("\r\n", "\n", s, fixed = TRUE)
  s <- gsub("\n", "\r\n", s, fixed = TRUE)
  s <- sub("take part?\r\nPlease", "take part?\nPlease", s, fixed = TRUE)
  expect_true(grepl("take part?\nPlease", s, fixed = TRUE))
  f <- withr::local_tempfile(fileext = ".csv")
  con <- file(f, "wb")
  writeBin(charToRaw(s), con)
  close(con)
  w <- nr_read_qualtrics(f, id = "ID")
  ref <- nr_read_qualtrics(ex(), id = "ID")
  expect_identical(w$responses, ref$responses)
  expect_identical(w$dictionary, ref$dictionary)
  expect_identical(w$dictionary$Label[w$dictionary$Column == "Consent"],
                   "Do you agree to take part?\nPlease read the information sheet.")
})
