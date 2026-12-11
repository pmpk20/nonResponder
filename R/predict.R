#' Assumed probability of not responding to the next wave
#'
#' Runs the prior score ([nr_score_prior()]) and the break-off transfer score
#' ([nr_score_breakoff()]), mean-matches each to the assumed rate
#' ([nr_calibrate()]), and mixes them: `p = mix * p_A + (1 - mix) * p_B`. The
#' mix is a heuristic with no evidence that it beats either component; its
#' ranks can change with the rate. When the break-off score cannot be
#' computed, the output is the prior score alone and `Score_Basis` says why.
#'
#' Without next-wave outcomes these are assumed probabilities to plan
#' fieldwork, not validated predictions; score them with [nr_evaluate()] once
#' the next wave arrives. `Probability_At_Rate_Low` and `_High` are rate
#' scenarios at the ends of the benchmark range: they show dependence on the
#' level only, not uncertainty in weights, transfer or model form.
#'
#' @param w An `nr_wave` after [nr_map()] (and optionally [nr_add_burden()]).
#' @param rate Required: an `nr_rate` (e.g. from [nr_benchmark()]) or a number
#'   with `rate_source`.
#' @param rate_source Required when `rate` is a number.
#' @param outcome `"no_complete"` or `"no_record"`.
#' @param mix Weight of the break-off score in the mix, 0 to 1.
#' @param weights Weight table, default [nr_weights].
#' @return An `nr_prediction`: `table` (one row per completer to be scored,
#'   ranked) plus the score objects, rate and settings.
#' @examples
#' f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
#' w <- nr_status(nr_read_qualtrics(f, id = "ID"), consent = "Consent")
#' w <- nr_map(w, age = "Age", panel = "Panel", device = "Device",
#'   mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0),
#'                   unmatched = "missing", scores = "prior"),
#'   blocks = list(B1 = c("B1_Q1", "B1_Q2"), B2 = c("Age", "Gender", "Education"),
#'                 B3 = c("B3_Q1", "B3_Q2"), B4 = c("B4_Q1", "B4_Q2"),
#'                 B5 = c("B5_Q1", "Further", "Comment")))
#' pr <- nr_predict(w, rate = nr_benchmark("opt_in_multi", gap_months = 6))
#' head(pr$table)
#' @export
nr_predict <- function(w, rate, rate_source = NULL, outcome = "no_complete", mix = 0.5,
                       weights = nonResponder::nr_weights) {
  outcome <- match.arg(outcome, c("no_complete", "no_record"))
  if (missing(rate)) {
    cli::cli_abort("{.arg rate} is required: use {.fn nr_benchmark}, or a number with {.arg rate_source}.")
  }
  r <- as_nr_rate(rate, rate_source, outcome)
  if (!is.numeric(mix) || length(mix) != 1 || is.na(mix) || mix < 0 || mix > 1) {
    cli::cli_abort("{.arg mix} must be a single number from 0 to 1.")
  }
  B <- nr_score_prior(w, outcome, weights)
  A <- nr_score_breakoff(w)
  ok <- identical(A$status, "ok")
  if (ok) stopifnot(identical(A$ids$Response_Id, B$ids$Response_Id))
  m <- if (ok) mix else 0
  combine <- function(rr) {
    pB <- as.numeric(nr_calibrate(B$eta, rr, outcome = outcome))
    pA <- if (ok) as.numeric(nr_calibrate(A$eta, rr, outcome = outcome)) else rep(NA_real_, length(pB))
    list(B = pB, A = pA, M = if (m > 0) m * pA + (1 - m) * pB else pB)
  }
  main <- combine(r)
  scen <- function(v) {
    if (is.na(v)) return(rep(NA_real_, length(main$M)))
    combine(nr_rate(v, r$rate_source, outcome))$M
  }
  basis <- if (ok) sprintf("mix: %.2f x break-off transfer + %.2f x prior", m, 1 - m) else
    paste("prior only:", A$reason)
  p <- main$M
  n <- length(p)
  tab <- tibble::tibble(ID = B$ids$Participant_Id, Response_Id = B$ids$Response_Id)
  if ("panel" %in% names(w$persons)) {
    tab$Panel <- w$persons$panel[match(tab$Response_Id, w$persons$Response_Id)]
  }
  tab$Probability_Of_Not_Responding_Next_Wave <- p
  tab$Rank_1_Is_Most_Likely_To_Respond <- as.integer(rank(p, ties.method = "min"))
  tab$Percentile <- round(100 * (rank(p) - 1) / max(n - 1, 1), 2)
  tab$Probability_Prior <- main$B
  tab$Probability_Breakoff_Transfer <- main$A
  tab$Rank_Difference_Prior_Vs_Breakoff <- if (ok) {
    as.integer(rank(main$B, ties.method = "min") - rank(main$A, ties.method = "min"))
  } else NA_integer_
  tab$Probability_At_Rate_Low <- scen(r$low)
  tab$Probability_At_Rate_High <- scen(r$high)
  for (f in unname(family_names)) tab[[paste0("Contribution_", f)]] <- B$families[[f]]
  tab$Rate_Used <- r$rate
  tab$Rate_Source <- r$rate_source
  tab$Outcome_Definition <- outcome
  tab$Mix_Weight <- m
  tab$Score_Basis <- basis
  tab <- tab[order(tab$Rank_1_Is_Most_Likely_To_Respond, tab$ID), ]
  structure(list(table = tab, prior = B, breakoff = A, rate = r, outcome = outcome, mix = m,
                 mix_requested = mix, basis = basis, map = w$map, created = Sys.Date(),
                 version = as.character(utils::packageVersion("nonResponder"))),
            class = "nr_prediction")
}

#' @export
print.nr_prediction <- function(x, ...) {
  cat(sprintf("<nr_prediction> %d completers; assumed rate %.3f (%s)\n",
              nrow(x$table), x$rate$rate, x$outcome))
  cat("Rate source:", x$rate$rate_source, "\n")
  cat("Basis:", x$basis, "\n")
  cat("Assumed probabilities to plan fieldwork, not validated predictions.\n")
  print(utils::head(x$table[, c("ID", "Probability_Of_Not_Responding_Next_Wave",
                                "Rank_1_Is_Most_Likely_To_Respond")]))
  invisible(x)
}
