#' Score predictions against observed next-wave outcomes
#'
#' Once the next wave is in: AUC, within-group concordance (e.g. within
#' panel), Brier score against constant-rate baselines (the assumed rate and
#' the observed rate), calibration intercept and slope, and decile lift, for
#' the mix, the prior score and the break-off score.
#'
#' @param pred An `nr_prediction` from [nr_predict()].
#' @param outcomes A data frame with one row per participant: `id_col` and
#'   `outcome_col` (1 = did not respond, by the prediction's outcome
#'   definition; 0 = responded).
#' @param group Optional grouping for within-group C: a column of
#'   `pred$table` (e.g. `"Panel"`) or a vector in `pred$table` row order.
#' @param id_col,outcome_col Column names in `outcomes`.
#' @param ineligible Optional name of a column in `outcomes` flagging people
#'   who were not eligible for the next wave (died, moved abroad, out of
#'   scope): `TRUE` or 1 = ineligible. They are left out of every metric, as
#'   panel studies do when modelling attrition, and their outcome may be
#'   missing. Without it, any missing outcome is an error.
#' @param issued Name of a column in `outcomes` saying whether each person
#'   was issued (invited to) the next wave: `TRUE` or 1 = issued, `FALSE` or 0
#'   = not issued, `NA` = not known. Only issued people are scored; the rest
#'   are left out and counted, because "no next-wave record" from someone who
#'   was never invited (or whose record cannot be linked) is not nonresponse
#'   (Watson and Cernat 2026). Without it, everyone is assumed issued, with a
#'   warning.
#' @param started Optional name of a column in `outcomes`: 1 = left a
#'   next-wave record (started), 0 = no record. Adds `stages`: each score
#'   judged on not starting (everyone issued) and on not completing among
#'   starters, since the two stages select different people (Distler, Coban
#'   and Trappmann 2026). People with no record must have outcome 1.
#' @param subgroups Optional names of columns in `outcomes` (e.g.
#'   `c("Age_Band", "Education")`); their cross-classification is used for
#'   `subgroup_calibration`: observed vs mean predicted rate and AUC in each
#'   cell, so a score that is right on average but wrong for some groups shows.
#' @return An `nr_evaluation`: `metrics`, `deciles`, `fifths` (calibration by
#'   predicted fifth), `components` (AUC of each family's contribution to the
#'   prior score), `predictors` (per mapped predictor: the weight assumed and
#'   the direction the data show; needs a prediction from [nr_predict()]),
#'   `stages` and `subgroup_calibration` (when asked for), `exclusions`
#'   (people left out, by reason: `ineligible`, `not_issued`,
#'   `issued_unknown`) and `excluded` (their total).
#' @examples
#' \dontrun{
#' ev <- nr_evaluate(pr, outcomes, group = "Panel")
#' ev$metrics
#' # died or moved abroad before the next wave: outcome left blank, flagged
#' ev <- nr_evaluate(pr, outcomes, ineligible = "Ineligible")
#' # some people were never invited, or their invitation status is unknown
#' ev <- nr_evaluate(pr, outcomes, issued = "Issued")
#' ev$exclusions
#' }
#' @export
nr_evaluate <- function(pred, outcomes, group = NULL, id_col = "ID", outcome_col = "Did_Not_Respond",
                        ineligible = NULL, issued = NULL, started = NULL, subgroups = NULL) {
  if (!inherits(pred, "nr_prediction")) cli::cli_abort("{.arg pred} must be an {.cls nr_prediction}.")
  if (!is.null(started) && !(is.character(started) && length(started) == 1)) {
    cli::cli_abort("{.arg started} must be one column name in {.arg outcomes}.")
  }
  if (!is.null(subgroups) && !(is.character(subgroups) && length(subgroups) >= 1)) {
    cli::cli_abort("{.arg subgroups} must be column names in {.arg outcomes}.")
  }
  a <- align_outcomes(pred, outcomes, id_col, outcome_col, ineligible, issued, group = group,
                      extra_cols = c(started, subgroups))
  t <- a$table; y <- a$y; g <- a$group
  sc <- list(Mix = t$Probability_Of_Not_Responding_Next_Wave, Prior = t$Probability_Prior)
  if (!all(is.na(t$Probability_Breakoff_Transfer))) sc$Breakoff_Transfer <- t$Probability_Breakoff_Transfer
  rate <- t$Rate_Used[1]
  metrics <- do.call(rbind, lapply(names(sc), function(s) {
    p <- sc[[s]]
    cb <- calib(y, p)
    d <- decile10(p)
    tibble::tibble(Score = s, N = length(y), Events = sum(y), Observed_Rate = mean(y),
                   Mean_Predicted = mean(p), AUC = auc(y, p),
                   Within_Group_C = if (is.null(g)) NA_real_ else within_c(y, p, g),
                   Brier = mean((y - p)^2), Brier_Constant_Assumed = mean((y - rate)^2),
                   Brier_Constant_Observed = mean((y - mean(y))^2),
                   Calibration_Intercept = cb[[1]], Calibration_Slope = cb[[2]],
                   Top_Decile_Lift = mean(y[d == 10]) / mean(y))
  }))
  deciles <- do.call(rbind, lapply(names(sc), function(s) {
    p <- sc[[s]]
    d <- decile10(p)
    tibble::tibble(Score = s, Decile = 1:10, N = tabulate(d, 10),
                   Events = vapply(1:10, function(k) sum(y[d == k]), 0),
                   Mean_Predicted = vapply(1:10, function(k) mean(p[d == k]), 0))
  }))
  deciles$Rate <- deciles$Events / deciles$N
  deciles$Lift <- deciles$Rate / mean(y)
  fifths <- do.call(rbind, lapply(names(sc), function(s) {
    p <- sc[[s]]
    f <- as.integer(ceiling(rank(p, ties.method = "first") * 5 / length(p)))
    tibble::tibble(Score = s, Fifth = 1:5, N = tabulate(f, 5),
                   Mean_Predicted = vapply(1:5, function(k) mean(p[f == k]), 0),
                   Observed_Rate = vapply(1:5, function(k) mean(y[f == k]), 0))
  }))
  cc <- grep("^Contribution_", names(t), value = TRUE)
  components <- tibble::tibble(Component = sub("^Contribution_", "", cc),
                               AUC = vapply(cc, function(c) auc(y, as.numeric(t[[c]])), 0, USE.NAMES = FALSE))
  stages <- NULL
  if (!is.null(started)) {
    st <- outcomes[[started]][a$rows]
    st <- suppressWarnings(as.numeric(if (is.logical(st)) as.integer(st) else as.character(st)))
    if (anyNA(st) || !all(st %in% c(0, 1))) cli::cli_abort("{.field {started}} must be 0 or 1 for everyone scored.")
    if (any(st == 0 & y == 0)) cli::cli_abort("{sum(st == 0 & y == 0)} participant{?s} did not start but ha{?s/ve} outcome 0 (responded).")
    stages <- do.call(rbind, lapply(names(sc), function(s) {
      p <- sc[[s]]
      one <- function(stage, k, yy) tibble::tibble(Stage = stage, Score = s, N = sum(k), Events = sum(yy[k]),
                                                   Observed_Rate = mean(yy[k]), Mean_Predicted = mean(p[k]),
                                                   AUC = auc(yy[k], p[k]))
      rbind(one("not_started", rep(TRUE, length(y)), 1 - st),
            one("not_completed_given_started", st == 1, y))
    }))
  }
  subgroup_calibration <- NULL
  if (!is.null(subgroups)) {
    cell <- do.call(paste, c(lapply(subgroups, function(v) {
      x <- as.character(outcomes[[v]][a$rows]); x[is.na(x) | !nzchar(x)] <- "(missing)"; x
    }), sep = " x "))
    subgroup_calibration <- do.call(rbind, lapply(names(sc), function(s) {
      p <- sc[[s]]
      do.call(rbind, lapply(sort(unique(cell)), function(k) {
        i <- cell == k
        tibble::tibble(Score = s, Subgroup = k, N = sum(i), Events = sum(y[i]), Observed_Rate = mean(y[i]),
                       Mean_Predicted = mean(p[i]), Difference = mean(y[i]) - mean(p[i]), AUC = auc(y[i], p[i]))
      }))
    }))
    attr(subgroup_calibration, "by") <- paste(subgroups, collapse = " x ")
  }
  predictors <- predictor_directions(pred, t, y)
  structure(list(metrics = metrics, deciles = deciles, fifths = fifths, components = components,
                 predictors = predictors, stages = stages, subgroup_calibration = subgroup_calibration,
                 outcome = pred$outcome, exclusions = a$exclusions, excluded = sum(a$exclusions$N)),
            class = "nr_evaluation")
}

#' @export
print.nr_evaluation <- function(x, ...) {
  cat(sprintf("<nr_evaluation> outcome %s\n", x$outcome))
  m <- x$metrics
  num <- vapply(m, is.numeric, TRUE)
  m[num] <- lapply(m[num], round, 3)
  print(as.data.frame(m), row.names = FALSE)
  if (!is.null(x$predictors) && nrow(x$predictors)) {
    d <- x$predictors[x$predictors$Assumed_Sign != 0 & !x$predictors$Agrees, ]
    if (nrow(d)) cat(sprintf("Data point the other way from the assumed weight: %s\n", paste(d$Predictor, collapse = ", ")))
  }
  invisible(x)
}

# Per mapped predictor: weight assumed, AUC of the predictor alone (above 0.5 =
# higher values go with more nonresponse) and whether the two agree in sign.
predictor_directions <- function(pred, t, y) {
  B <- pred$prior
  if (is.null(B) || is.null(B$z) || !"Response_Id" %in% names(t)) return(NULL)
  r <- match(t$Response_Id, B$ids$Response_Id)
  if (anyNA(r)) return(NULL)
  z <- B$z[r, , drop = FALSE]
  tm <- B$terms
  a <- vapply(tm$Predictor, function(v) auc(y, z[, v]), 0, USE.NAMES = FALSE)
  assumed <- as.integer(sign(tm$Weight_Per_SD))
  seen <- as.integer(sign(round(a - 0.5, 10)))
  tibble::tibble(Predictor = tm$Predictor, Family = tm$Family, Evidence = tm$Evidence,
                 Weight_Per_SD = tm$Weight_Per_SD, Assumed_Sign = assumed,
                 AUC_Alone = a, Data_Sign = seen, Agrees = assumed == 0 | assumed == seen)
}

auc <- function(y, p) {
  n1 <- sum(y); n0 <- length(y) - n1
  if (n1 == 0 || n0 == 0) return(NA_real_)
  (sum(rank(p)[y == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}

within_c <- function(y, p, g) {
  num <- 0; den <- 0
  for (k in split(seq_along(y), g, drop = TRUE)) {
    n1 <- sum(y[k]); n0 <- length(k) - n1
    if (n1 > 0 && n0 > 0) { num <- num + auc(y[k], p[k]) * n1 * n0; den <- den + n1 * n0 }
  }
  if (den == 0) NA_real_ else num / den
}

calib <- function(y, p) {
  lp <- stats::qlogis(pmin(pmax(p, 1e-6), 1 - 1e-6))
  one <- rep(1, length(y))
  # glm.fit directly: the same fits as glm(y ~ 1, offset = lp) and glm(y ~ lp)
  f1 <- suppressWarnings(stats::glm.fit(cbind(one), y, offset = lp, family = stats::binomial()))
  f2 <- suppressWarnings(stats::glm.fit(cbind(one, lp), y, family = stats::binomial()))
  c(unname(f1$coefficients[1]), unname(f2$coefficients[2]))
}

decile10 <- function(p) as.integer(ceiling(rank(p, ties.method = "first") * 10 / length(p)))

# Matches outcomes to the prediction table and applies the ineligible and
# issued filters. Returns the kept table rows, the 0/1 outcome, the group and
# a count of everyone left out by reason.
align_outcomes <- function(pred, outcomes, id_col, outcome_col, ineligible = NULL, issued = NULL,
                           group = NULL, extra_cols = character(0)) {
  if (!is.data.frame(outcomes)) cli::cli_abort("{.arg outcomes} must be a data frame.")
  for (a in c("ineligible", "issued")) {
    v <- get(a)
    if (!is.null(v) && !(is.character(v) && length(v) == 1)) {
      cli::cli_abort("{.arg {a}} must be one column name in {.arg outcomes}.")
    }
  }
  miss <- setdiff(c(id_col, outcome_col, ineligible, issued, extra_cols), names(outcomes))
  if (length(miss)) cli::cli_abort("{.arg outcomes} has no column{?s} {.field {miss}}.")
  ids <- as.character(outcomes[[id_col]])
  if (anyDuplicated(ids)) {
    d <- unique(ids[duplicated(ids)])
    cli::cli_abort("{.arg outcomes} has duplicate {.field {id_col}} values (e.g. {.val {utils::head(d, 3)}}); give one row per participant.")
  }
  t <- pred$table
  at <- match(as.character(t$ID), ids)
  if (anyNA(at)) cli::cli_abort("{sum(is.na(at))} predicted participant{?s} ha{?s/ve} no outcome row in {.arg outcomes}.")
  g <- NULL
  if (!is.null(group)) {
    g <- if (is.character(group) && length(group) == 1 && group %in% names(t)) t[[group]] else
      if (length(group) == nrow(t)) group else
        cli::cli_abort("{.arg group} must name a column of the prediction table or have one value per row.")
  }
  flag01 <- function(col, allow_na) {
    e <- outcomes[[col]][at]
    e <- if (is.logical(e)) e else {
      n <- suppressWarnings(as.numeric(as.character(e)))
      if (any(!is.na(n) & !n %in% c(0, 1)) || any(is.na(n) & !is.na(e) & nzchar(as.character(e)))) {
        cli::cli_abort("{.field {col}} must be TRUE/FALSE or 1/0.")
      }
      n == 1
    }
    if (!allow_na && anyNA(e)) cli::cli_abort("{.field {col}} must be TRUE/FALSE or 1/0, with no missing values.")
    e
  }
  n_inel <- n_not <- n_unk <- 0L
  keep <- rep(TRUE, nrow(t))
  if (!is.null(ineligible)) {
    e <- flag01(ineligible, FALSE)
    n_inel <- sum(e)
    keep <- keep & !e
  }
  if (!is.null(issued)) {
    s <- flag01(issued, TRUE)
    n_unk <- sum(keep & is.na(s))
    n_not <- sum(keep & !is.na(s) & !s)
    keep <- keep & !is.na(s) & s
  } else {
    cli::cli_warn(c("No {.arg issued} column: everyone is assumed to have been invited to the next wave.",
                    "i" = "People never invited, or not linked, would count as nonrespondents. Give {.arg issued} (TRUE, FALSE or NA = unknown)."),
                  class = "nr_issued_unknown", .frequency = "regularly", .frequency_id = "nr_issued_unknown")
  }
  if (!any(keep)) cli::cli_abort("No predicted participant is left after the {.arg ineligible} and {.arg issued} filters.")
  ex <- tibble::tibble(Reason = c("ineligible", "not_issued", "issued_unknown"),
                       N = as.integer(c(n_inel, n_not, n_unk)))
  if (sum(ex$N)) {
    parts <- sprintf("%d %s", ex$N[ex$N > 0], gsub("_", " ", ex$Reason[ex$N > 0]))
    cli::cli_inform("Left out {sum(ex$N)} participant{?s}: {paste(parts, collapse = ', ')}.")
  }
  t <- t[keep, , drop = FALSE]
  at <- at[keep]
  if (!is.null(g)) g <- g[keep]
  y <- outcomes[[outcome_col]][at]
  if (anyNA(y)) {
    hint <- if (is.null(ineligible)) " If they were ineligible (died, moved abroad), flag them with {.arg ineligible}." else ""
    cli::cli_abort(paste0("{sum(is.na(y))} predicted participant{?s} ha{?s/ve} no outcome.", hint))
  }
  y <- suppressWarnings(as.numeric(y))
  if (anyNA(y) || !all(y %in% c(0, 1))) cli::cli_abort("{.field {outcome_col}} must be 0 or 1.")
  list(table = t, y = y, group = g, rows = at, keep = keep, exclusions = ex)
}
