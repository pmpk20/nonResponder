test_that("block map risk sets: completers in every block, break-offs up to their exit", {
  w <- panel_map()
  rs <- nonResponder:::risk_sets(w)
  P <- w$persons
  expect_identical(rs$source, "block map")
  expect_identical(rs$periods$Name, names(panel_blocks))
  n_rows <- tabulate(rs$pp$Row, nrow(P))
  expect_true(all(n_rows[P$Status == "complete"] == 5))
  expect_equal(sum(rs$pp$Event), sum(P$Status == "breakoff"))
  r <- w$responses[match(P$Response_Id, w$responses$ResponseId), ]
  bo <- P$Status == "breakoff"
  expect_equal(n_rows[bo], (as.numeric(r$Progress[bo]) + 10) / 20)   # the simulated exit block
  last <- tapply(rs$pp$Period, rs$pp$Row, max)
  expect_true(all(rs$pp$Event[rs$pp$Event == 1] == 1 &
                  rs$pp$Period[rs$pp$Event == 1] == last[as.character(rs$pp$Row[rs$pp$Event == 1])]))
  expect_gt(rs$progress_rho, 0.9)
})

test_that("no block map and no exposure gives no risk sets", {
  expect_null(nonResponder:::risk_sets(panel_map(blocks = NULL)))
})

test_that("a block map out of survey order is flagged against Progress", {
  rev_blocks <- rev(panel_blocks)
  expect_warning(nonResponder:::risk_sets(panel_map(blocks = rev_blocks)), "survey order")
})

test_that("periods with no events are pooled with the previous period", {
  pp <- tibble::tibble(Row = c(1, 1, 1, 2, 2, 2, 3), Period = c(1, 2, 3, 1, 2, 3, 1),
                       Event = c(0, 0, 0, 0, 0, 1, 1))
  expect_identical(nonResponder:::pool_periods(pp, 4)$group, c(1L, 1L, 2L, NA))
  pp2 <- tibble::tibble(Row = c(1, 1, 2), Period = c(1, 2, 1), Event = c(0, 0, 1))
  expect_identical(nonResponder:::pool_periods(pp2, 2)$group, c(1L, 1L))
})

test_that("pooling never crosses a term's entry point, and reports barriers it had to remove", {
  pp <- data.frame(Period = c(1, 1, 2, 2, 3, 3, 4, 4), Event = c(1, 0, 1, 0, 0, 0, 1, 0))
  # period 3 has no events; a term enters after period 2, so 3 must join 4, not 2
  res <- nonResponder:::pool_periods(pp, 4, barriers = 2L)
  expect_identical(res$group, c(1L, 2L, 3L, 3L))
  expect_length(res$removed, 0)
  # barriers on both sides of period 3: one must be removed and reported
  res2 <- nonResponder:::pool_periods(pp, 4, barriers = c(2L, 3L))
  expect_length(res2$removed, 1)
  expect_false(any(is.na(res2$group)))
})

test_that("score A does not depend on where a predictor is centred when a zero-event block follows it", {
  drop_b3_exits <- function(w) {
    r <- w$responses
    ans <- function(v) !is.na(r[[v]]) & nzchar(r[[v]])
    b3 <- w$status$Status == "breakoff" & (ans("B3_Q1") | ans("B3_Q2")) & !ans("B4_Q1") & !ans("B4_Q2")
    w$responses <- r[!b3, ]
    w$status <- w$status[!b3, ]
    w
  }
  w1 <- drop_b3_exits(panel_wave())
  w2 <- w1
  w2$responses$Age <- as.character(as.numeric(w2$responses$Age) + 50)
  s1 <- suppressMessages(suppressWarnings(nr_score_breakoff(panel_map(w1))))
  s2 <- suppressMessages(suppressWarnings(nr_score_breakoff(panel_map(w2))))
  expect_identical(s1$status, "ok")
  expect_equal(stats::cor(s1$eta, s2$eta, method = "spearman"), 1, tolerance = 1e-8)
})
