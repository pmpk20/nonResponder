test_that("persons hold consented starters with coded predictors", {
  w <- panel_map()
  p <- w$persons
  expect_equal(nrow(p), 3000)
  expect_setequal(unique(p$Status), c("complete", "breakoff"))
  expect_identical(p$Score, p$Status == "complete")
  expect_true(all(p$female %in% c(0, 1, NA)))
  expect_true(all(is.na(p$female[w$responses$Gender[match(p$Response_Id, w$responses$ResponseId)] == "Prefer not to say"])))
  expect_equal(p$log_duration, log(as.numeric(w$responses$`Duration (in seconds)`[match(p$Response_Id, w$responses$ResponseId)])))
  expect_identical(w$levels$panel[1], "A")
  expect_identical(w$levels$device, c("desktop", "mobile", "tablet"))
})

test_that("positions come from nr_col, then the block map, then the recipe", {
  w <- panel_map()
  pos <- stats::setNames(w$map$Position, w$map$Predictor)
  expect_identical(pos[["age"]], "B2")
  expect_identical(pos[["further_involvement"]], "B5")
  expect_identical(pos[["mobile"]], "entry")
  expect_identical(pos[["log_duration"]], "completion_only")
  w2 <- suppressMessages(nr_map(panel_wave(), age = nr_col("Age", position = "entry"),
                                mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0), unmatched = "missing")))
  expect_identical(w2$map$Position[w2$map$Predictor == "age"], "entry")
  w3 <- suppressMessages(nr_map(panel_wave(), age = "Age"))
  expect_true(is.na(w3$map$Position[w3$map$Predictor == "age"]))
})

test_that("unknown values are errors naming them (numeric-coded vs choice-text exports)", {
  w <- panel_wave()
  expect_error(nr_map(w, female = nr_col("Gender", codes = c("1" = 1, "2" = 0))), "Female")
  expect_error(nr_map(w, female = nr_col("Gender", codes = c(Female = 1, Male = 0))), "Prefer not to say")
  w$responses$Gender <- ifelse(w$responses$Gender == "Female", "1", ifelse(w$responses$Gender == "Male", "2", "3"))
  m <- suppressMessages(nr_map(w, female = nr_col("Gender", codes = c("1" = 1, "2" = 0), missing = "3")))
  expect_true(all(m$persons$female %in% c(0, 1, NA)))
  expect_error(nr_map(w, age = "Nope"), "Nope")
})

test_that("mapping rules are enforced", {
  w <- panel_wave()
  expect_error(nr_map(w, mystery = "Age"), "type")
  expect_error(nr_map(w, mystery = nr_col("Age", type = "numeric", scores = "prior")), "literature weight")
  expect_error(nr_map(w, panel = "Panel", auto = FALSE), "non-null literature weight")
  w0 <- w; w0$responses$Zero <- "0"
  expect_error(nr_map(w0, age = "Age", consent_time = "Zero"), "positive")
  expect_error(nr_map(w, age = "Age", blocks = list(B1 = "Nope")), "Nope")
  expect_error(nr_map(w, age = "Age", blocks = list(B1 = "Age", B2 = "Age")), "more than one block")
  expect_error(nr_map(nr_read_qualtrics(panel_file(), id = "ID"), age = "Age"), "nr_status")
})

test_that("nr_map reports matched weight share", {
  expect_message(nr_map(panel_wave(), age = "Age", auto = FALSE), "Matched 1 of 22")
  w <- suppressMessages(nr_map(panel_wave(), age = "Age", auto = FALSE))
  ref <- nr_weights[nr_weights$Outcome == "no_complete", ]
  expect_equal(attr(w$map, "weight_share"),
               abs(ref$Reference_Weight_Per_SD[ref$Predictor == "age"]) / sum(abs(ref$Reference_Weight_Per_SD)))
})

test_that("start hour band and weekend are derived from a date-time column", {
  w <- suppressMessages(nr_map(panel_wave(), age = "Age", start_hour_band = "StartDate", weekend = "StartDate"))
  p <- w$persons
  r <- w$responses[match(p$Response_Id, w$responses$ResponseId), ]
  h <- as.integer(substr(r$StartDate, 12, 13))
  expect_identical(p$start_hour_band[h == 13][1], "12-17")
  expect_identical(p$start_hour_band[h == 3][1], "00-05")
  wd <- as.POSIXlt(as.POSIXct(r$StartDate, tz = "UTC"))$wday
  expect_identical(p$weekend, as.numeric(wd %in% c(0, 6)))
  expect_identical(w$levels$start_hour_band[1], "12-17")
})

test_that("completers marked not invited are kept for training but not scored", {
  w <- panel_wave()
  w$responses$Invite <- "1"
  comp <- which(w$status$Status == "complete")
  w$responses$Invite[comp[1:10]] <- "0"
  w <- nr_status(w, consent = "Consent", invited = "Invite", screen_out = FALSE)
  expect_equal(sum(!w$status$Invited), 10)
  m <- suppressMessages(nr_map(w, age = "Age"))
  expect_equal(sum(m$persons$Status == "complete"), length(comp))
  expect_equal(sum(m$persons$Score), length(comp) - 10)
  w$responses$Invite[comp[11]] <- "maybe"
  expect_error(nr_status(w, consent = "Consent", invited = "Invite"), "maybe")
})

test_that("blank cells can be coded with blank =; by default they are missing", {
  w <- panel_wave()
  w$responses$Dup <- ifelse(seq_len(nrow(w$responses)) %% 10 == 0, "true", "")
  m <- suppressMessages(nr_map(w, age = "Age",
    duplicate_flag = nr_col("Dup", type = "binary", codes = c(true = 1), blank = 0)))
  p <- m$persons
  dup <- w$responses$Dup[match(p$Response_Id, w$responses$ResponseId)]
  expect_true(all(p$duplicate_flag[dup == "true"] == 1))
  expect_true(all(p$duplicate_flag[dup == ""] == 0))
  m0 <- suppressMessages(nr_map(w, age = "Age",
    duplicate_flag = nr_col("Dup", type = "binary", codes = c(true = 1))))
  expect_true(all(is.na(m0$persons$duplicate_flag[dup == ""])))
  w$responses$Dup[w$responses$Dup == ""] <- NA
  m1 <- suppressMessages(nr_map(w, age = "Age",
    duplicate_flag = nr_col("Dup", type = "binary", codes = c(true = 1), blank = 0)))
  expect_equal(m1$persons$duplicate_flag, p$duplicate_flag)
  expect_error(nr_col("Dup", codes = c(true = 1, 0)), "blank")
  expect_error(nr_col("Dup", blank = c(0, 1)), "blank")
  expect_error(suppressMessages(nr_map(w, age = "Age",
    duplicate_flag = nr_col("Dup", type = "binary", codes = c(true = 1), blank = "no"))), "blank")
  expect_error(suppressMessages(nr_map(w, age = "Age",
    duplicate_flag = nr_col("Dup", type = "binary", codes = c(true = 1), blank = 2))), "binary")
})

test_that("codes on a numeric predictor add text mappings and keep ordinary numbers", {
  w <- panel_wave()
  cr <- match(w$status$Response_Id[w$status$Status == "complete"][1:3], w$responses$ResponseId)
  w$responses$Age[cr[1]] <- "16 years old"
  w$responses$Age[cr[2]] <- "Prefer not to say"
  m <- suppressMessages(nr_map(w, age = nr_col("Age", codes = c("16 years old" = 16),
                                               missing = "Prefer not to say", winsorise = FALSE)))
  p <- m$persons
  raw <- w$responses$Age[match(p$Response_Id, w$responses$ResponseId)]
  num <- suppressWarnings(as.numeric(raw))
  expect_equal(p$age[!is.na(num)], num[!is.na(num)])
  expect_equal(p$age[raw == "16 years old"], 16)
  expect_true(is.na(p$age[raw == "Prefer not to say"]))
  w$responses$Age[cr[3]] <- "ninety"
  expect_error(nr_map(w, age = nr_col("Age", codes = c("16 years old" = 16),
                                      missing = "Prefer not to say")), "ninety")
  m2 <- suppressMessages(nr_map(w, age = nr_col("Age", codes = c("16 years old" = 16),
                                                missing = "Prefer not to say", unmatched = "missing")))
  expect_true(is.na(m2$persons$age[m2$persons$Response_Id == w$responses$ResponseId[cr[3]]]))
})

test_that("unparseable values of a numeric predictor suggest missing or codes", {
  w <- panel_wave()
  cr <- match(w$status$Response_Id[w$status$Status == "complete"][1], w$responses$ResponseId)
  w$responses$Age[cr] <- "16 years old"
  expect_error(nr_map(w, age = "Age"), "codes = c")
  expect_error(nr_map(w, age = "Age"), "missing")
})
