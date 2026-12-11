panel_file <- function(f = "nr_example_panel.csv") system.file("extdata", f, package = "nonResponder")
panel_blocks <- list(B1 = c("B1_Q1", "B1_Q2"), B2 = c("Age", "Gender", "Education"),
                     B3 = c("B3_Q1", "B3_Q2"), B4 = c("B4_Q1", "B4_Q2"),
                     B5 = c("B5_Q1", "Further", "Comment"))
# The example panel has no screen-outs (and no QSF), so it says so.
# Fixtures are built once per test run and reused: R objects are copied on
# modification, so a test that changes one cannot affect another.
.fixtures <- new.env(parent = emptyenv())
memo <- function(key, build) {
  if (is.null(.fixtures[[key]])) assign(key, build(), envir = .fixtures)
  .fixtures[[key]]
}
panel_wave <- function() {
  memo("wave", function() suppressMessages(
    nr_status(nr_read_qualtrics(panel_file(), id = "ID"), consent = "Consent", screen_out = FALSE)))
}
panel_map <- function(w, blocks = panel_blocks, ...) {
  if (missing(w) && ...length() == 0) {
    key <- if (is.null(blocks)) "map_noblocks" else if (identical(blocks, panel_blocks)) "map" else ""
    if (nzchar(key)) return(memo(key, function() build_panel_map(panel_wave(), blocks)))
  }
  if (missing(w)) w <- panel_wave()
  build_panel_map(w, blocks, ...)
}
# Predictions on the example panel (cached): rate 0.4 by default; "write" =
# rate 0.45 with a 0.35-0.55 range, as the writing tests use.
panel_pred <- function(rate = 0.4, blocks = panel_blocks) {
  key <- paste("pred", rate, is.null(blocks))
  memo(key, function() {
    m <- if (is.null(blocks)) panel_map(blocks = NULL) else panel_map()
    if (identical(rate, "write")) nr_predict(m, nr_rate(0.45, "own judgement: test", low = 0.35, high = 0.55))
    else nr_predict(m, rate, rate_source = "test")
  })
}
build_panel_map <- function(w, blocks, ...) {
  suppressMessages(nr_map(w,
    age = nr_col("Age", winsorise = FALSE),
    female = nr_col("Gender", codes = c(Female = 1, Male = 0), missing = "Prefer not to say"),
    education_1to5 = nr_col("Education", codes = c("No qualifications" = 1, GCSE = 2, "A-level" = 3,
                                                   Degree = 4, Postgraduate = 5),
                            missing = "Prefer not to say", scores = "prior"),
    low_education = nr_col("Education", type = "binary",
                           codes = c("No qualifications" = 1, GCSE = 1, "A-level" = 0, Degree = 0,
                                     Postgraduate = 0), missing = "Prefer not to say"),
    mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0), unmatched = "missing",
                    scores = "prior"),
    device = nr_col("Device", codes = c(desktop = "desktop", mobile = "mobile", tablet = "tablet")),
    panel = "Panel",
    log_duration = "Duration (in seconds)",
    further_involvement = nr_col("Further", codes = c(Yes = 1, No = 0)),
    blocks = blocks, auto = FALSE, ...))
}

# nr_evaluate without the issued-status warning (tests that are not about it).
ev0 <- function(...) withCallingHandlers(nr_evaluate(...), nr_issued_unknown = function(w) invokeRestart("muffleWarning"))
