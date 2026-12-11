#' Construct an assumed overall nonresponse rate
#'
#' @param rate Assumed share of wave-1 completers who will not respond, in (0, 1).
#' @param rate_source Where the number comes from: a citation, or
#'   "own judgement: ..." with the reasoning.
#' @param outcome `"no_complete"` (did not complete the next wave) or
#'   `"no_record"` (left no next-wave record).
#' @param low,high Optional ends of a judgemental range (rate scenarios): give
#'   both or neither, with `low <= rate <= high`.
#' @param rows Optional benchmark rows behind the rate.
#' @param range_type What `low` and `high` are: `"spread"` (a judgemental
#'   spread of published values) or `"prediction_interval"` (from
#'   [nr_rate_model()]).
#' @param model Optional fitted model behind the rate.
#' @return An object of class `nr_rate`.
#' @examples
#' nr_rate(0.5, rate_source = "own judgement: similar panel last year")
#' @export
nr_rate <- function(rate, rate_source, outcome = "no_complete",
                    low = NA_real_, high = NA_real_, rows = NULL,
                    range_type = c("spread", "prediction_interval"), model = NULL) {
  range_type <- match.arg(range_type)
  outcome <- match.arg(outcome, c("no_complete", "no_record"))
  check_prob <- function(x, nm) {
    if (!is.numeric(x) || length(x) != 1 || is.na(x) || x <= 0 || x >= 1) {
      cli::cli_abort("{.arg {nm}} must be a single number between 0 and 1 (exclusive).")
    }
  }
  check_prob(rate, "rate")
  na_low <- length(low) == 1 && is.na(low)
  na_high <- length(high) == 1 && is.na(high)
  if (na_low != na_high) cli::cli_abort("Give {.arg low} and {.arg high} together, or neither.")
  if (!na_low) {
    check_prob(low, "low")
    check_prob(high, "high")
    if (low > rate) cli::cli_abort("{.arg low} ({low}) is above {.arg rate} ({rate}).")
    if (high < rate) cli::cli_abort("{.arg high} ({high}) is below {.arg rate} ({rate}).")
  }
  if (!is.character(rate_source) || length(rate_source) != 1 || !nzchar(rate_source)) {
    cli::cli_abort("{.arg rate_source} must say where the rate comes from.")
  }
  structure(list(rate = rate, low = low, high = high, rate_source = rate_source,
                 outcome = outcome, rows = rows, range_type = range_type, model = model),
            class = "nr_rate")
}

# How to describe an nr_rate's low and high, everywhere they are printed.
range_text <- function(r) {
  if (is.na(r$low)) return("")
  if (identical(r$range_type, "prediction_interval")) {
    lev <- if (!is.null(r$model)) attr(r$model, "level") else NA
    return(sprintf("%.3f to %.3f: %s prediction interval for a new survey from a design-level model of published rates (associations across surveys, not causal effects)",
                   r$low, r$high, if (is.na(lev %||% NA)) "a" else sprintf("an %.0f%%", 100 * lev)))
  }
  sprintf("%.3f to %.3f: a judgemental spread of published values, not a confidence interval", r$low, r$high)
}

#' @export
print.nr_rate <- function(x, ...) {
  rng <- if (is.na(x$low)) "" else paste0(" (range ", range_text(x), ")")
  cat(sprintf("Assumed next-wave nonresponse: %.3f%s\nOutcome: %s\nSource: %s\n",
              x$rate, rng, x$outcome, x$rate_source))
  invisible(x)
}

as_nr_rate <- function(rate, rate_source = NULL, outcome = "no_complete") {
  if (inherits(rate, "nr_rate")) {
    if (!identical(rate$outcome, outcome)) {
      cli::cli_abort("The rate's outcome ({rate$outcome}) differs from {.arg outcome} ({outcome}).")
    }
    return(rate)
  }
  if (is.null(rate_source)) {
    cli::cli_abort(c("A bare number needs {.arg rate_source}.",
                     "i" = "Use {.fn nr_benchmark} or give a citation or 'own judgement: ...'."))
  }
  nr_rate(rate, rate_source, outcome)
}

#' Choose an assumed nonresponse rate from published benchmarks
#'
#' Selects rows of [nr_retention_benchmarks] with the same outcome definition
#' and panel type, starting at wave 1, and a gap between `band[1] * gap_months`
#' and `band[2] * gap_months`; keeps one row per survey (closest gap, then the
#' earliest later wave). The rate is their median; the range is their minimum
#' and maximum, a judgemental spread of published values, not a confidence
#' interval.
#'
#' @param panel_type One of the `Panel_Type` values in [nr_retention_benchmarks].
#' @param gap_months Months between the waves.
#' @param outcome Outcome definition; only `"no_complete"` rows exist so far.
#' @param band Two positive multipliers (`band[1] <= band[2]`) defining the
#'   accepted gap window.
#' @return An `nr_rate` object.
#' @examples
#' nr_benchmark("probability_interviewer", gap_months = 18)
#' @export
nr_benchmark <- function(panel_type, gap_months, outcome = "no_complete",
                         band = c(0.5, 2)) {
  b <- nonResponder::nr_retention_benchmarks
  types <- sort(unique(b$Panel_Type))
  if (!is.character(panel_type) || length(panel_type) != 1 || !panel_type %in% types) {
    cli::cli_abort("{.arg panel_type} must be one of {.val {types}}.")
  }
  if (!is.numeric(gap_months) || length(gap_months) != 1 || is.na(gap_months) || gap_months <= 0) {
    cli::cli_abort("{.arg gap_months} must be a single positive number.")
  }
  if (!is.numeric(band) || length(band) != 2 || anyNA(band) || any(band <= 0) || band[1] > band[2]) {
    cli::cli_abort("{.arg band} must be two positive numbers with {.code band[1] <= band[2]}.")
  }
  outcome <- match.arg(outcome, c("no_complete", "no_record"))
  cand <- b[b$Outcome_Definition == outcome & b$Panel_Type == panel_type &
              b$Wave_From == 1L, ]
  if (nrow(cand) == 0) {
    cli::cli_abort("No benchmark rows use outcome {.val {outcome}} for {.val {panel_type}} yet.")
  }
  keep <- cand[cand$Gap_Months >= band[1] * gap_months &
                 cand$Gap_Months <= band[2] * gap_months, ]
  keep <- keep[order(keep$Survey, abs(keep$Gap_Months - gap_months), keep$Wave_To), ]
  keep <- keep[!duplicated(keep$Survey), ]
  if (nrow(keep) < 2) {
    near <- cand[order(abs(cand$Gap_Months - gap_months)), ]
    near_txt <- sprintf("%s: %.0f%% at %.1f months", near$Survey,
                        100 * near$Nonresponse_Rate, near$Gap_Months)
    cli::cli_abort(c(
      "Fewer than two surveys match {.val {panel_type}} at about {gap_months} months.",
      "i" = "Nearest rows:", stats::setNames(near_txt, rep("*", length(near_txt))),
      "i" = "Widen {.arg band} or pass your own number with {.arg rate_source}."))
  }
  vals <- keep$Nonresponse_Rate
  nr_rate(stats::median(vals), low = min(vals), high = max(vals),
          rate_source = paste0("nr_benchmark('", panel_type, "', ", gap_months,
                               "): median of ", paste(keep$Survey, collapse = "; ")),
          outcome = outcome, rows = keep)
}

#' Predict the overall nonresponse rate from survey design features
#'
#' The level of next-wave nonresponse (how many) is a property of the survey
#' design, separate from individual rankings. This fits a small meta-regression of published rates on
#' design features, `logit(rate) ~ formula`, across [nr_retention_benchmarks]
#' (plus any rows you add, e.g. your own earlier waves), and predicts the rate
#' for your survey with a prediction interval. Use the result as `rate` in
#' [nr_predict()]: the individual scores (who) stay separate from the level.
#'
#' Rows from the same survey are down-weighted so each survey counts once. The
#' coefficients are associations across published surveys, not causal
#' effects of design choices (Klingwort, Bakker and Toepoel 2026). With few
#' rows the interval is wide; that is the honest answer.
#'
#' Derived features available to `formula`: `Recruitment` (`opt_in` for
#' `opt_in_*` panel types, otherwise `probability`) and `Interviewer` (`TRUE`
#' for `probability_interviewer`). Any other column you put in `formula` must
#' exist in every row, including those of `extra` and `design`.
#'
#' @param panel_type,gap_months Your survey's panel type (as in
#'   [nr_retention_benchmarks]) and gap in months.
#' @param design Optional one-row data frame of further design features of your
#'   survey named in `formula`.
#' @param formula Right-hand side of the model, on the logit of the rate.
#' @param extra Optional extra benchmark rows with at least `Survey`,
#'   `Panel_Type`, `Gap_Months`, `Nonresponse_Rate` (and `Outcome_Definition`,
#'   `Wave_From`, defaulting to the requested outcome and 1).
#' @param outcome Outcome definition.
#' @param level Coverage of the prediction interval.
#' @param first_wave_only Use only rows starting at wave 1.
#' @return An `nr_rate` whose `low` and `high` are a prediction interval and
#'   whose `model` is the fitted `lm` (attribute `level`).
#' @examples
#' r <- nr_rate_model("opt_in_multi", gap_months = 6)
#' r
#' summary(r$model)
#' @export
nr_rate_model <- function(panel_type, gap_months, design = NULL,
                          formula = ~ log(Gap_Months) + Recruitment, extra = NULL,
                          outcome = "no_complete", level = 0.8, first_wave_only = TRUE) {
  outcome <- match.arg(outcome, c("no_complete", "no_record"))
  if (!is.numeric(gap_months) || length(gap_months) != 1 || is.na(gap_months) || gap_months <= 0) {
    cli::cli_abort("{.arg gap_months} must be a single positive number.")
  }
  if (!is.numeric(level) || length(level) != 1 || level <= 0 || level >= 1) {
    cli::cli_abort("{.arg level} must be a single number between 0 and 1.")
  }
  if (!inherits(formula, "formula") || length(formula) != 2) {
    cli::cli_abort("{.arg formula} must be a one-sided formula, e.g. {.code ~ log(Gap_Months) + Recruitment}.")
  }
  b <- as.data.frame(nonResponder::nr_retention_benchmarks)
  if (!is.null(extra)) {
    if (!is.data.frame(extra)) cli::cli_abort("{.arg extra} must be a data frame.")
    need <- c("Survey", "Panel_Type", "Gap_Months", "Nonresponse_Rate")
    miss <- setdiff(need, names(extra))
    if (length(miss)) cli::cli_abort("{.arg extra} has no column{?s} {.field {miss}}.")
    extra <- as.data.frame(extra)
    if (!"Outcome_Definition" %in% names(extra)) extra$Outcome_Definition <- outcome
    if (!"Wave_From" %in% names(extra)) extra$Wave_From <- 1L
    for (nm in setdiff(names(b), names(extra))) extra[[nm]] <- NA
    for (nm in setdiff(names(extra), names(b))) b[[nm]] <- NA
    b <- rbind(b, extra[, names(b)])
  }
  types <- sort(unique(b$Panel_Type))
  if (!is.character(panel_type) || length(panel_type) != 1 || !panel_type %in% types) {
    cli::cli_abort("{.arg panel_type} must be one of {.val {types}}.")
  }
  b <- b[b$Outcome_Definition == outcome & (!first_wave_only | b$Wave_From == 1L), ]
  derive <- function(d) {
    d$Recruitment <- ifelse(grepl("^opt_in", d$Panel_Type), "opt_in", "probability")
    d$Interviewer <- d$Panel_Type == "probability_interviewer"
    d
  }
  b <- derive(b)
  new <- data.frame(Panel_Type = panel_type, Gap_Months = gap_months)
  if (!is.null(design)) {
    if (!is.data.frame(design) || nrow(design) != 1) cli::cli_abort("{.arg design} must be a one-row data frame.")
    new <- cbind(new, design[, setdiff(names(design), names(new)), drop = FALSE])
  }
  new <- derive(new)
  vars <- all.vars(formula)
  miss <- setdiff(vars, names(new))
  if (length(miss)) cli::cli_abort("Your survey has no value for {.field {miss}}: give it in {.arg design}.")
  miss <- setdiff(vars, names(b))
  if (length(miss)) cli::cli_abort("The benchmark rows have no column {.field {miss}}: add it to every row via {.arg extra}.")
  b <- b[stats::complete.cases(b[, vars, drop = FALSE]) & b$Nonresponse_Rate > 0 & b$Nonresponse_Rate < 1, ]
  p <- ncol(stats::model.matrix(formula, b))
  if (nrow(b) < p + 2) {
    cli::cli_abort("Only {nrow(b)} usable benchmark row{?s} for {p} model term{?s}: simplify {.arg formula} or add rows with {.arg extra}.")
  }
  b$Logit_Rate <- stats::qlogis(b$Nonresponse_Rate)
  b$Survey_Weight <- 1 / as.numeric(table(b$Survey)[b$Survey])
  fit <- stats::lm(stats::update(formula, Logit_Rate ~ .), data = b, weights = b$Survey_Weight)
  for (v in vars) if (is.character(b[[v]]) && !new[[v]] %in% b[[v]]) {
    cli::cli_abort("{.field {v}} = {.val {new[[v]]}} does not occur in the benchmark rows.")
  }
  # A new survey counts as one survey: weight 1 in the prediction interval.
  pi <- stats::predict(fit, newdata = new, interval = "prediction", level = level, weights = 1)
  attr(fit, "level") <- level
  rt <- stats::plogis(pi[1, ])
  nr_rate(unname(rt["fit"]), outcome = outcome, low = unname(rt["lwr"]), high = unname(rt["upr"]),
          rows = tibble::as_tibble(b), range_type = "prediction_interval", model = fit,
          rate_source = sprintf("nr_rate_model('%s', %s): logit(rate) %s fitted to %d rows from %d surveys",
                                panel_type, format(gap_months), paste(deparse(formula), collapse = ""),
                                nrow(b), length(unique(b$Survey))))
}
