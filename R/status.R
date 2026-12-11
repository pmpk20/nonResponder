#' Classify every response's status
#'
#' Statuses, in order of precedence: `preview`, `test` (from
#' `DistributionChannel`, or from the Qualtrics `Status` column when
#' `DistributionChannel` is absent), `spam` (Qualtrics `Status` 8, 9 or 12, or
#' text containing "spam"), `no_consent` (user-supplied consent column not
#' passed, even if the survey then ended early), `screen_out` (see below),
#' `breakoff` (consented, not finished), `complete` (consented, finished, not
#' screened out). Several completes for one participant are an error unless
#' `duplicates` picks a rule. Nothing is classified by a silent default:
#' unrecognised values are errors.
#'
#' **Screen-outs.** Qualtrics records a response that the survey flow ended
#' early (an `EndSurvey` element) as finished, so `Finished` alone is not
#' trusted. Screen-outs come from the `screen_out` column if one is given,
#' else from the QSF flow through [nr_add_burden()]. The usual order is
#' `nr_status()`, then [nr_add_burden()] (which reclassifies the responses the
#' QSF flow screened out), then [nr_map()]; [nr_add_burden()] may also run
#' first. If neither source is available by [nr_map()], screen-outs are
#' counted as complete and [nr_map()] warns. A screen-out who did not consent
#' is `no_consent`.
#'
#' @param w An `nr_wave` from [nr_read_qualtrics()] (optionally after
#'   [nr_add_burden()]).
#' @param consent Name of the consent column, or `NULL` if there is none.
#' @param consent_pass Values of `consent` that mean consent was given (for a
#'   choice-text export, e.g. `"Yes"`).
#' @param screen_out Name of a column marking screen-outs, `NULL` (default) to
#'   take them from the QSF ([nr_add_burden()]), or `FALSE` to declare that
#'   the survey has no screen-outs. Accepted column values: `1`/`TRUE`/`Yes`
#'   (screened out) and `0`/`FALSE`/`No`/blank (not). A column (or `FALSE`)
#'   overrides the QSF.
#' @param duplicates `"error"`, `"first"` (earliest `RecordedDate`) or
#'   `"most_complete"` (highest `Progress`, then earliest).
#' @param date_format Format of `RecordedDate` if it is not ISO
#'   (`"%Y-%m-%d %H:%M:%S"`), e.g. `"%m/%d/%Y %H:%M"` after Excel re-saving.
#'   Only used to order duplicates.
#' @param invited Name of a column marking which completers will be invited to
#'   the next wave (`1`/`TRUE`/`Yes` invited, `0`/`FALSE`/`No` not, e.g. after
#'   quality checks), or `NULL` (all are). Completers not invited stay in the
#'   break-off model's training data but are not scored.
#' @return The `nr_wave` with a `status` table.
#' @examples
#' f <- system.file("extdata", "nr_example_qualtrics.csv", package = "nonResponder")
#' w <- nr_read_qualtrics(f, id = "ID")
#' w <- nr_status(w, consent = "Consent", screen_out = "Screened", duplicates = "first")
#' w
#' # With the survey's QSF instead of a screen-out column:
#' \dontrun{
#' w <- nr_status(nr_read_qualtrics("my_export.csv", id = "ResponseId"),
#'                consent = "Consent", consent_pass = "Yes")
#' w <- nr_add_burden(w, qsf = "my_survey.qsf")
#' }
#' @export
nr_status <- function(w, consent = NULL, consent_pass = "1", screen_out = NULL,
                      duplicates = c("error", "first", "most_complete"),
                      date_format = NULL, invited = NULL) {
  if (!inherits(w, "nr_wave")) {
    cli::cli_abort("{.arg w} must be an {.cls nr_wave} from {.fn nr_read_qualtrics}.")
  }
  duplicates <- match.arg(duplicates)
  no_screen_out <- isFALSE(screen_out)
  if (!is.null(screen_out) && !no_screen_out && !(is.character(screen_out) && length(screen_out) == 1)) {
    cli::cli_abort("{.arg screen_out} must be a column name, {.code NULL} (from the QSF) or {.code FALSE} (no screen-outs).")
  }
  r <- w$responses
  miss <- setdiff(c("Finished", if (!no_screen_out) screen_out, consent, invited), names(r))
  if (length(miss)) cli::cli_abort("Missing column{?s}: {.field {miss}}.")

  chan <- distribution_channel(r)
  spam <- is_spam(r)
  fin <- parse_flag(r$Finished, "Finished", yes = c("1", "TRUE"), no = c("0", "FALSE"),
                    allow_blank = FALSE)
  so_qsf <- exposure_screen_outs(w)
  so_source <- if (no_screen_out) "none_declared" else if (!is.null(screen_out)) "column" else
    if (!is.null(so_qsf)) "qsf" else "none"
  so <- switch(so_source,
    column = parse_flag(r[[screen_out]], screen_out, yes = c("1", "TRUE", "YES"),
                        no = c("0", "FALSE", "NO"), allow_blank = TRUE),
    qsf = r$ResponseId %in% so_qsf,
    rep(FALSE, nrow(r)))
  real <- !chan %in% c("preview", "test") & !spam
  ok_consent <- if (is.null(consent)) {
    rep(TRUE, nrow(r))
  } else {
    cv <- as.character(r[[consent]])
    if (any(real) && !any(cv[real] %in% consent_pass)) {
      found <- unique(cv[real])
      cli::cli_abort(c("No response has {.field {consent}} in {.arg consent_pass} ({.val {consent_pass}}).",
                       "i" = "Values found: {.val {found}}. Set {.arg consent_pass} to the value(s) meaning consent."))
    }
    cv %in% consent_pass
  }
  st <- ifelse(chan == "preview", "preview",
        ifelse(chan == "test", "test",
        ifelse(spam, "spam",
        ifelse(!ok_consent, "no_consent",
        ifelse(so, "screen_out",
        ifelse(fin, "complete", "breakoff"))))))

  pid <- trimws(as.character(r[[w$id]]))
  s <- tibble::tibble(Response_Id = r$ResponseId, Participant_Id = pid,
                      Status = st, Kept = TRUE)
  lv <- c("complete", "breakoff", "screen_out", "no_consent", "spam", "test", "preview")
  n_st <- table(factor(st, levels = lv))
  n_st <- n_st[n_st > 0]
  cli::cli_inform("Status: {paste(names(n_st), n_st, collapse = ', ')}.")
  comp <- which(s$Status == "complete")
  blank <- comp[is.na(pid[comp]) | !nzchar(pid[comp])]
  if (length(blank)) {
    cli::cli_abort("{length(blank)} complete{?s} ha{?s/ve} a blank or missing participant ID in {.field {w$id}} (data rows: {paste(blank, collapse = ', ')}).")
  }
  dup_ids <- unique(pid[comp][duplicated(pid[comp])])
  if (length(dup_ids)) {
    if (duplicates == "error") {
      cli::cli_abort(c(
        "{length(dup_ids)} participant{?s} ha{?s/ve} more than one complete (duplicate IDs).",
        "i" = "Set {.arg duplicates} to {.val first} or {.val most_complete}."))
    }
    dup_rows <- comp[pid[comp] %in% dup_ids]
    when <- recorded_time(r, dup_rows, date_format)
    prog <- suppressWarnings(as.numeric(r$Progress))
    for (d in dup_ids) {
      rows <- comp[pid[comp] == d]
      ord <- if (duplicates == "first") order(when[rows]) else order(-prog[rows], when[rows])
      s$Kept[rows[ord][-1]] <- FALSE
    }
    cli::cli_inform("Dropped {sum(!s$Kept)} duplicate complete{?s} ({duplicates}).")
  }
  s$Invited <- TRUE
  if (!is.null(invited)) {
    cmp <- s$Status == "complete"
    s$Invited[cmp] <- parse_flag(r[[invited]][cmp], invited, yes = c("1", "TRUE", "YES"),
                                 no = c("0", "FALSE", "NO"), allow_blank = FALSE)
  }
  w$status <- s
  w$status_args <- list(consent = consent, consent_pass = consent_pass, screen_out = screen_out,
                        duplicates = duplicates, date_format = date_format, invited = invited,
                        screen_out_source = so_source)
  w
}

# Preview/test flag per row: DistributionChannel if present, else Qualtrics Status.
distribution_channel <- function(r) {
  if ("DistributionChannel" %in% names(r)) {
    chan <- tolower(trimws(as.character(r$DistributionChannel)))
    chan[is.na(chan)] <- ""
    return(chan)
  }
  if ("Status" %in% names(r)) {
    s <- tolower(trimws(as.character(r$Status)))
    return(ifelse(s %in% c("1", "survey preview"), "preview",
           ifelse(s %in% c("2", "survey test"), "test", "")))
  }
  cli::cli_inform("No {.field DistributionChannel} or {.field Status} column: previews and tests cannot be detected.")
  rep("", nrow(r))
}

is_spam <- function(r) {
  if (!"Status" %in% names(r)) return(rep(FALSE, nrow(r)))
  s <- tolower(trimws(as.character(r$Status)))
  s %in% c("8", "9", "12") | grepl("spam", s, fixed = TRUE)
}

# Parse a yes/no column; unknown values are an error naming them.
parse_flag <- function(x, name, yes, no, allow_blank) {
  v <- toupper(trimws(as.character(x)))
  if (allow_blank) v[is.na(v)] <- ""
  ok_no <- if (allow_blank) c(no, "") else no
  bad <- is.na(v) | !(v %in% c(yes, ok_no))
  if (any(bad)) {
    vals <- unique(as.character(x[bad]))
    cli::cli_abort("Unrecognised {.field {name}} values {.val {vals}} in data rows: {paste(which(bad), collapse = ', ')}.")
  }
  v %in% yes
}

# Parse RecordedDate for the rows that need ordering; never sort text.
recorded_time <- function(r, rows, date_format) {
  out <- rep(NA_real_, nrow(r))
  if (!"RecordedDate" %in% names(r)) {
    out[rows] <- rows
    return(out)
  }
  x <- as.character(r$RecordedDate[rows])
  fmts <- c(date_format, "%Y-%m-%d %H:%M:%S", "%Y-%m-%d %H:%M", "%Y-%m-%dT%H:%M:%S")
  t <- rep(NA_real_, length(x))
  for (f in fmts) {
    todo <- is.na(t)
    t[todo] <- as.numeric(as.POSIXct(x[todo], format = f, tz = "UTC"))
  }
  if (anyNA(t)) {
    cli::cli_abort(c("Cannot parse {.field RecordedDate} for duplicate completes: {.val {unique(x[is.na(t)])}}.",
                     "i" = "Set {.arg date_format}, e.g. {.val %m/%d/%Y %H:%M}."))
  }
  out[rows] <- t
  out
}
