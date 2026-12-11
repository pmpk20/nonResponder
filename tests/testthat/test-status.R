ex <- function(f = "nr_example_qualtrics.csv") system.file("extdata", f, package = "nonResponder")
w0 <- function() nr_read_qualtrics(ex(), id = "ID")
st <- function(w, dup = "first") nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = dup)

test_that("statuses are classified with the planted counts", {
  w <- st(w0())
  tab <- table(w$status$Status)
  expect_equal(unname(as.integer(tab[c("preview", "test", "screen_out", "no_consent", "breakoff")])),
               c(10L, 2L, 8L, 6L, 60L))
  expect_equal(sum(w$status$Status == "complete"), 214)
  expect_equal(sum(w$status$Status == "complete" & w$status$Kept), 211)
})

test_that("several completes for one participant are an error by default", {
  expect_error(nr_status(w0(), consent = "Consent", screen_out = "Screened"), "duplicate")
})

test_that("a break-off plus a complete is not a duplicate", {
  s <- st(w0())$status
  both <- intersect(s$Participant_Id[s$Status == "breakoff"], s$Participant_Id[s$Status == "complete"])
  expect_length(both, 2)
  expect_true(all(s$Kept[s$Status == "complete" & s$Participant_Id %in% both]))
})

test_that("Finished coded as True/False or logical gives the same status", {
  a <- st(w0())
  w <- w0()
  w$responses$Finished <- ifelse(w$responses$Finished == "1", "True", "False")
  b <- st(w)
  expect_identical(a$status$Status, b$status$Status)
  w$responses$Finished <- w$responses$Finished == "True"
  c <- st(w)
  expect_identical(a$status$Status, c$status$Status)
})

test_that("most_complete keeps the record with highest progress", {
  w <- w0()
  s0 <- st(w)$status
  cc <- s0$Participant_Id[s0$Status == "complete"]
  dup <- cc[duplicated(cc)][1]                    # a participant with two completes
  rows <- which(w$responses$ID == dup & s0$Status == "complete")
  w$responses$Progress[rows[1]] <- "99"
  s <- st(w, "most_complete")$status
  kept <- s$Response_Id[s$Participant_Id == dup & s$Kept & s$Status == "complete"]
  expect_identical(kept, w$responses$ResponseId[rows[2]])
})

test_that("unresolvable Finished values are an error listing rows", {
  w <- w0()
  w$responses$Finished[50] <- "maybe"
  expect_error(st(w), "Finished")
})

test_that("screen-outs are not trusted as complete even though Finished is 1", {
  w <- w0()
  s <- st(w)$status
  so <- s$Status == "screen_out"
  expect_true(all(w$responses$Finished[so] == "1"))
})

test_that("nr_status reports the status counts", {
  w <- nr_read_qualtrics(panel_file(), id = "ID")
  msgs <- character(0)
  withCallingHandlers(w <- nr_status(w, consent = "Consent"),
                      message = function(m) { msgs <<- c(msgs, conditionMessage(m)); invokeRestart("muffleMessage") })
  tab <- table(w$status$Status)
  txt <- paste(msgs, collapse = " ")
  expect_match(txt, "Status:")
  for (s in names(tab)) expect_match(txt, paste(s, tab[[s]]), fixed = TRUE)
})
