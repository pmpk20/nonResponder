#' Shift risk scores so their mean equals an assumed rate
#'
#' Adds one constant `a` on the log-odds scale so that the mean predicted
#' probability equals the assumed rate. Ranks and slopes are unchanged. This is
#' mean matching to an assumed rate, not calibration against outcomes.
#'
#' @param eta Risk scores on the log-odds scale.
#' @param rate An `nr_rate` (e.g. from [nr_benchmark()]) or a number with
#'   `rate_source`.
#' @param rate_source Required when `rate` is a number.
#' @param outcome Outcome definition the rate refers to.
#' @return Probabilities with attributes `intercept` and `rate`.
#' @examples
#' p <- nr_calibrate(c(-1, 0, 2), 0.4, rate_source = "own judgement: example")
#' mean(p)
#' @export
nr_calibrate <- function(eta, rate, rate_source = NULL, outcome = "no_complete") {
  r <- as_nr_rate(rate, rate_source, outcome)
  if (!is.numeric(eta) || length(eta) == 0) {
    cli::cli_abort("{.arg eta} must be a numeric vector with at least one value.")
  }
  if (anyNA(eta) || any(!is.finite(eta))) {
    cli::cli_abort("{.arg eta} has missing or infinite values.")
  }
  f <- function(a) mean(stats::plogis(a + eta)) - r$rate
  lo <- stats::qlogis(r$rate) - max(eta) - 1
  hi <- stats::qlogis(r$rate) - min(eta) + 1
  a <- stats::uniroot(f, c(lo, hi), tol = 1e-10)$root
  p <- stats::plogis(a + eta)
  structure(p, intercept = a, rate = r)
}
