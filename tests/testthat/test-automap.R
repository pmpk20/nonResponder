auto_wave <- function() {
  w <- panel_wave()
  r <- w$responses
  r$`MetaInfo_Operating System` <- rep(c("iPhone", "Android 15", "Windows NT 10.0", "Macintosh", "iPad", ""),
                                       length.out = nrow(r))
  r$Q_DuplicateRespondent <- rep(c("true", "", ""), length.out = nrow(r))
  w$responses <- r
  w
}

test_that("nr_map auto-maps Qualtrics built-in fields and says so", {
  expect_message(w <- nr_map(auto_wave(), age = "Age"), "Auto-mapped")
  m <- w$map
  expect_true(all(c("log_duration", "mobile", "device", "duplicate_flag", "start_hour_band", "weekend") %in% m$Predictor))
  expect_identical(m$Column[m$Predictor == "mobile"], "MetaInfo_Operating System")
  p <- w$persons
  r <- w$responses[match(p$Response_Id, w$responses$ResponseId), ]
  os <- r$`MetaInfo_Operating System`
  expect_true(all(p$mobile[os %in% c("iPhone", "Android 15")] == 1))
  expect_true(all(p$mobile[os %in% c("Windows NT 10.0", "Macintosh")] == 0))
  expect_true(all(is.na(p$mobile[os %in% c("iPad", "")])))
  expect_true(all(p$device[os == "iPad"] == "tablet"))
  expect_true(all(p$device[os == ""] == "unknown"))
  expect_identical(sort(unique(p$duplicate_flag)), c(0, 1))
})

test_that("a predictor the user maps is not auto-mapped, and auto = FALSE turns it off", {
  w <- suppressMessages(nr_map(auto_wave(), age = "Age", log_duration = nr_col("Duration (in seconds)", transform = "none")))
  expect_identical(w$map$Transform[w$map$Predictor == "log_duration"], "none")
  w <- suppressMessages(nr_map(auto_wave(), age = "Age", auto = FALSE))
  expect_identical(w$map$Predictor, "age")
})

test_that("auto-mapping alone is enough to call nr_map", {
  w <- suppressMessages(nr_map(auto_wave()))
  expect_true(all(c("log_duration", "mobile") %in% w$map$Predictor))
})
