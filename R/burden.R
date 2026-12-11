#' Add realised burden, break-off periods and screen-outs from surveyBurden
#'
#' Calls `surveyBurden::respondent_burden(by = "block")` on the raw responses
#' (all of them, before any filtering) and turns the result into periods at
#' risk of break-off: the QSF blocks each respondent was routed into and
#' shown. Also adds realised burden shown (`realised_burden`,
#' `realised_share_loops`) as predictors. Needs surveyBurden (0.2.0 or later,
#' with `respondent_burden()`); without it this is an error, never a silent
#' skip. A per-block table made earlier (the columns of
#' `respondent_burden(by = "block")`) can be passed as `exposure` instead,
#' which does not need surveyBurden.
#'
#' **Screen-outs.** Qualtrics records a response ended by an `EndSurvey`
#' element of the survey flow as finished. `respondent_burden()` classifies
#' each response as `"complete"`, `"breakoff"` or `"screen_out"` from the QSF
#' flow, and [nr_status()] uses that classification for screen-outs unless a
#' `screen_out` column (or `screen_out = FALSE`) was given. Run
#' `nr_add_burden()` after [nr_status()] and before [nr_map()]: it recomputes
#' the statuses with the same [nr_status()] settings (it may also run before
#' [nr_status()]). After [nr_map()] a change of status is an error: run
#' [nr_map()] again. A screen-out who did not consent stays `no_consent`.
#'
#' When the export was read from a CSV with its ImportId row, that row is
#' passed on, so every column is matched to its QSF question whatever it is
#' called.
#'
#' Respondents with unresolved loops, branches or routing conflicts are
#' counted; if more than 5% of break-offs are affected, [nr_score_breakoff()]
#' warns.
#'
#' @param w An `nr_wave`.
#' @param qsf Path to the survey's QSF file (or a `qsf_raw` object).
#' @param exposure Optional per-block table instead of `qsf`, with columns
#'   `response_id`, `block_name`, `flow_order`, `routed_in`, `displayed`,
#'   `exit_block`, `outcome` and `points` (as from
#'   `surveyBurden::respondent_burden(by = "block")`). A table from older
#'   surveyBurden versions with `shown_points` instead of `points` is also
#'   accepted.
#' @param id_col,furthest,furthest_col,loop_iterations,embedded Passed to
#'   `surveyBurden::respondent_burden()`.
#' @return The `nr_wave` with `exposure`, `person_period`, `burden` and
#'   `exposure_quality` (and `status` recomputed if [nr_status()] ran first).
#' @examples
#' \dontrun{
#' w <- nr_read_qualtrics("my_export.csv", id = "ResponseId")
#' w <- nr_status(w, consent = "Consent", consent_pass = "Yes")
#' w <- nr_add_burden(w, qsf = "my_survey.qsf")
#' }
#' @export
nr_add_burden <- function(w, qsf = NULL, exposure = NULL, id_col = "ResponseId",
                          furthest = c("answered", "column"), furthest_col = NULL,
                          loop_iterations = c("driver", "observed"), embedded = NULL) {
  check_wave(w)
  furthest <- match.arg(furthest)
  loop_iterations <- match.arg(loop_iterations)
  if (is.null(exposure)) {
    if (is.null(qsf)) cli::cli_abort("Give {.arg qsf} (the survey's QSF) or an {.arg exposure} table.")
    if (!has_surveyburden()) {
      cli::cli_abort(c("{.fn nr_add_burden} needs the surveyBurden package (0.2.0 or later, with {.fn respondent_burden}).",
                       "i" = "Install it with {.code remotes::install_github(\"pmpk20/surveyBurden\")}."))
    }
    # surveyBurden's notes (header row, unsettled logic) are summarised by
    # nr_score_breakoff() and the About tab; its warnings still show.
    exposure <- suppressMessages(surveyBurden::respondent_burden(
      qsf, responses_for_surveyburden(w), by = "block", id_col = id_col,
      furthest = furthest, furthest_col = furthest_col,
      loop_iterations = loop_iterations, embedded = embedded))
  }
  if (!"points" %in% names(exposure) && "shown_points" %in% names(exposure)) {
    names(exposure)[names(exposure) == "shown_points"] <- "points"
  }
  need <- c("response_id", "block_name", "flow_order", "routed_in", "displayed",
            "exit_block", "outcome", "points")
  miss <- setdiff(need, names(exposure))
  if (length(miss)) cli::cli_abort("{.arg exposure} lacks column{?s} {.field {miss}}.")
  to_response_id <- function(x) {
    x <- as.character(x)
    if (identical(id_col, "ResponseId")) return(x)
    w$responses$ResponseId[match(x, as.character(w$responses[[id_col]]))]
  }
  ids <- to_response_id(exposure$response_id)
  exposure$response_id <- ids
  pp <- person_period(exposure)
  w$exposure <- tibble::as_tibble(exposure)
  w$person_period <- tibble::tibble(Response_Id = as.character(pp$response_id),
                                    Block_Name = trimws(as.character(pp$block_name)),
                                    Flow_Order = pp$flow_order, Points_Before = pp$points_before)
  routed <- exposure$routed_in %in% TRUE
  pts <- ifelse(routed & !is.na(exposure$points), exposure$points, 0)
  tot <- tapply(pts, ids, sum)
  bur <- tibble::tibble(Response_Id = names(tot), realised_burden = as.numeric(tot))
  if ("iterations" %in% names(exposure)) {
    lp <- tapply(ifelse(!is.na(exposure$iterations), pts, 0), ids, sum)
    bur$realised_share_loops <- ifelse(bur$realised_burden > 0,
                                       as.numeric(lp[bur$Response_Id]) / bur$realised_burden, NA_real_)
  }
  w$burden <- bur
  resp <- attr(exposure, "respondents")
  w$exposure_quality <- if (is.null(resp)) NULL else {
    rid <- to_response_id(resp$response_id)
    lo <- resp$unresolved_loops %in% TRUE
    br <- resp$n_unresolved_branches > 0
    co <- resp$n_routing_conflicts > 0
    list(n_unresolved_loops = sum(lo), n_unresolved_branches = sum(br),
         n_routing_conflicts = sum(co), affected = rid[lo | br | co], serious = rid[lo | co])
  }
  w <- restatus(w)
  add_burden_predictors(w)
}

# The responses for surveyBurden. A CSV read with its ImportId row gets that
# row back on top, so surveyBurden maps each column to its QSF question by
# ImportId (whatever the column is called) rather than by name.
responses_for_surveyburden <- function(w) {
  r <- as.data.frame(w$responses, stringsAsFactors = FALSE, optional = TRUE)
  imp <- w$dictionary$Import_Id[match(names(r), w$dictionary$Column)]
  if (all(is.na(imp))) return(r)
  hdr <- as.data.frame(as.list(ifelse(is.na(imp), "", sprintf('{"ImportId":"%s"}', imp))),
                       stringsAsFactors = FALSE, optional = TRUE)
  names(hdr) <- names(r)
  rbind(hdr, r)
}

# Screen-outs per ResponseId from the exposure table (NULL if there is none).
exposure_screen_outs <- function(w) {
  if (is.null(w$exposure)) return(NULL)
  unique(as.character(w$exposure$response_id[w$exposure$outcome %in% "screen_out"]))
}

# After nr_add_burden(), recompute statuses with the nr_status() settings so
# the QSF screen-outs are used (unless a screen_out column, or FALSE, was given).
restatus <- function(w) {
  a <- w$status_args
  if (is.null(w$status) || is.null(a) || !is.null(a$screen_out)) return(w)
  old <- w$status$Status
  w2 <- suppressMessages(do.call(nr_status, c(list(w), a[setdiff(names(a), "screen_out_source")])))
  changed <- sum(old != w2$status$Status)
  if (changed && !is.null(w$persons)) {
    cli::cli_abort(c("The QSF reclassifies {changed} response{?s} as screen-out{?s} (Qualtrics recorded {?it/them} as finished), but {.fn nr_map} has already built the persons table.",
                     "i" = "Run {.fn nr_add_burden} before {.fn nr_map}, then {.fn nr_map} again."))
  }
  if (changed) {
    n_done <- sum(w2$status$Status == "complete")
    cli::cli_inform("The QSF flow shows {changed} finished response{?s} {?was a screen-out/were screen-outs}: {n_done} complete.")
  }
  w2
}

# Port of surveyBurden::exposure_person_period(): rows at risk of break-off.
person_period <- function(x) {
  x <- x[order(match(x$response_id, unique(x$response_id)), x$flow_order), ]
  pts <- ifelse(x$routed_in %in% TRUE, x$points, 0)
  pts[is.na(pts)] <- 0
  cum <- stats::ave(pts, x$response_id, FUN = cumsum)
  x$points_before <- cum - pts
  keep <- (x$routed_in %in% TRUE & x$displayed %in% TRUE) | x$exit_block %in% TRUE
  out <- x[keep, ]
  out$period <- stats::ave(seq_len(nrow(out)), out$response_id, FUN = seq_along)
  out$event <- as.integer(out$exit_block %in% TRUE & out$outcome == "breakoff")
  out
}
