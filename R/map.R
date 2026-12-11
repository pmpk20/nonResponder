#' Map export columns to predictors
#'
#' Codes each named predictor through its recipe ([nr_recipes]) and the
#' [nr_col()] settings, records where it was measured, and builds the `persons`
#' table: one row per consented starter (completes and break-offs), with
#' `Score = TRUE` for the completers to be predicted. Names that are in
#' [nr_weights] can enter the prior score; any other name needs a `type` and
#' enters the break-off score only.
#'
#' Positions: `entry` (before the first question: device, start time, panel),
#' a block (the predictor enters the break-off hazard only after that block)
#' or `completion_only` (never enters the break-off hazard). A column's
#' position is, in order: `nr_col(position = )`; its block in `blocks`; its QSF
#' block read from `qsf` through the export's ImportId row; the recipe's
#' default; failing all, unknown (treated as completion-only by
#' [nr_score_breakoff()]). A mapped column whose QSF question is missing from
#' `qsf` is an error, never a silent default.
#'
#' @param w An `nr_wave` after [nr_status()] (and [nr_add_burden()], if used,
#'   so that QSF screen-outs are not counted as completes). Warns if
#'   screen-outs are unknown (no QSF, no `screen_out` column).
#' @param ... Predictors as `name = "Column"` or `name = nr_col(...)`.
#' @param blocks Optional ordered block map: a named list of export columns,
#'   one element per block in survey order. Used by [nr_score_breakoff()] when
#'   surveyBurden exposure is not available. Export column order is never used
#'   as a proxy for survey order.
#' @param qsf Optional QSF for positions: a file path (read with
#'   `surveyBurden::parse_qsf()`, so surveyBurden is needed) or a data frame
#'   with `question_id` and `block_name`. Use the same QSF as
#'   [nr_add_burden()] so block names match the periods at risk.
#' @param auto Auto-map Qualtrics built-in fields that every export has under
#'   the same name, for any predictor not given in `...`: `log_duration`
#'   (`Duration (in seconds)`), `mobile` and `device`
#'   (`MetaInfo_Operating System`: phones, tablets, desktops),
#'   `duplicate_flag` (`Q_DuplicateRespondent`, blank = 0), and
#'   `start_hour_band` and `weekend` (`StartDate`). The auto-mapped predictors
#'   are listed in a message. `FALSE` maps only what is given.
#' @param recipes Recipe table, default [nr_recipes].
#' @param weights Weight table, default [nr_weights].
#' @return The `nr_wave` with `persons`, `map`, `levels` and `blocks`.
#' @examples
#' f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
#' w <- nr_status(nr_read_qualtrics(f, id = "ID"), consent = "Consent", screen_out = FALSE)
#' w <- nr_map(w, age = "Age",
#'   female = nr_col("Gender", codes = c(Female = 1, Male = 0), missing = "Prefer not to say"),
#'   mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0), unmatched = "missing"),
#'   panel = "Panel",
#'   blocks = list(B1 = c("B1_Q1", "B1_Q2"), B2 = c("Age", "Gender", "Education")))
#' w$map
#' @export
nr_map <- function(w, ..., blocks = NULL, qsf = NULL, auto = TRUE,
                   recipes = nonResponder::nr_recipes, weights = nonResponder::nr_weights) {
  check_wave(w, "status")
  specs <- list(...)
  nms <- names(specs)
  if ((length(specs) && (is.null(nms) || any(!nzchar(nms)))) || anyDuplicated(nms)) {
    cli::cli_abort("Give each predictor once, as {.code name = \"Column\"} or {.code name = nr_col(...)}.")
  }
  if (isTRUE(auto)) {
    am <- auto_specs(w$responses, nms)
    if (length(am)) {
      cli::cli_inform(c("Auto-mapped Qualtrics fields: {paste0(names(am), ' (', vapply(am, `[[`, '', 'column'), ')')}.",
                        "i" = "Map a predictor yourself to override, or set {.code auto = FALSE}."))
      specs <- c(specs, am)
      nms <- names(specs)
    }
  }
  if (!length(specs)) {
    cli::cli_abort("Give each predictor once, as {.code name = \"Column\"} or {.code name = nr_col(...)}.")
  }
  specs <- lapply(specs, function(s) if (is.character(s) && length(s) == 1) nr_col(s) else s)
  if (!all(vapply(specs, inherits, TRUE, "nr_col"))) {
    cli::cli_abort("Each predictor must be a column name or an {.fn nr_col}.")
  }
  r <- w$responses
  if (!is.null(blocks)) check_blocks(blocks, names(r))
  warn_screen_out_unknown(w)
  st <- w$status
  keep <- st$Kept & st$Status %in% c("complete", "breakoff")
  inv <- if ("Invited" %in% names(st)) st$Invited else rep(TRUE, nrow(st))
  rows <- match(st$Response_Id[keep], r$ResponseId)
  persons <- tibble::tibble(Response_Id = st$Response_Id[keep], Participant_Id = st$Participant_Id[keep],
                            Status = st$Status[keep], Score = st$Status[keep] == "complete" & inv[keep])
  if (!any(persons$Score)) cli::cli_abort("No completers to score.")
  block_of <- if (is.null(blocks)) character(0) else
    stats::setNames(rep(names(blocks), lengths(blocks)), unlist(blocks, use.names = FALSE))
  qsf_of <- if (is.null(qsf)) character(0) else {
    if (all(is.na(w$dictionary$Import_Id))) {
      cli::cli_abort(c("The export has no ImportId row, so positions cannot be read from the QSF.",
                       "i" = "Read the CSV export (3 header rows), or use {.arg blocks} or {.code nr_col(position = )}."))
    }
    qsf_positions(w$dictionary, qsf_question_map(qsf))
  }
  map <- list(); levels <- list()
  for (nm in nms) {
    s <- specs[[nm]]
    if (!s$column %in% names(r)) cli::cli_abort("Column {.field {s$column}} (for {.val {nm}}) is not in the export.")
    rec <- recipes[recipes$Predictor == nm, ]
    if (is.null(s$type) && !nrow(rec)) {
      cli::cli_abort("{.val {nm}} is not in {.code nr_recipes}: give its {.arg type} in {.fn nr_col}.")
    }
    s$type <- s$type %||% rec$Type
    s$transform <- s$transform %||% (if (nrow(rec)) rec$Transform else "none")
    s$winsorise <- s$winsorise %||% (if (nrow(rec)) rec$Winsorise else identical(s$type, "numeric"))
    weighted <- nm %in% weights$Predictor
    sc <- s$scores %||% (if (weighted) c("prior", "breakoff") else "breakoff")
    if ("prior" %in% sc && !weighted) {
      cli::cli_abort("{.val {nm}} has no literature weight, so it cannot enter the prior score.")
    }
    if ("prior" %in% sc && s$type %in% c("categorical", "hour_band")) {
      cli::cli_abort("{.val {nm}} is categorical and cannot enter the prior score.")
    }
    pos <- s$position
    if (is.null(pos) && s$column %in% names(block_of)) pos <- unname(block_of[[s$column]])
    if (is.null(pos) && s$column %in% attr(qsf_of, "unmatched")) {
      cli::cli_abort(c("Column {.field {s$column}} (for {.val {nm}}) is a QSF question that is not in {.arg qsf}.",
                       "i" = "Check that the QSF matches this export, or give {.code nr_col(position = )}."))
    }
    if (is.null(pos) && s$column %in% names(qsf_of) && !is.na(qsf_of[[s$column]])) {
      pos <- unname(qsf_of[[s$column]])
    }
    if (is.null(pos) && nrow(rec) && !is.na(rec$Default_Position)) pos <- rec$Default_Position
    if (is.null(pos)) pos <- NA_character_
    val <- code_values(r[[s$column]][rows], s, nm)
    persons[[nm]] <- val
    out_type <- if (s$type == "hour_band") "categorical" else if (s$type == "weekend") "binary" else s$type
    if (out_type == "categorical") levels[[nm]] <- category_levels(val, s)
    map[[nm]] <- list(Predictor = nm, Column = s$column, Type = out_type,
                      Transform = s$transform, Winsorise = isTRUE(s$winsorise),
                      Position = pos, Scores = paste(sc, collapse = ","),
                      Weighted = weighted, N_Missing_Scored = sum(is.na(val[persons$Score])))
  }
  w$persons <- persons
  # one tibble from the row lists (a tibble per row, then rbind, was slow)
  fields <- c("Predictor", "Column", "Type", "Transform", "Winsorise", "Position", "Scores",
              "Weighted", "N_Missing_Scored")
  w$map <- tibble::as_tibble(stats::setNames(lapply(fields, function(f) unname(unlist(lapply(map, `[[`, f)))), fields))
  w$levels <- levels
  w$blocks <- blocks
  w <- add_burden_predictors(w)
  attr(w$map, "weight_share") <- report_map(w$map, weights)
  w
}

# Qualtrics built-in fields with the same name in every export.
auto_specs <- function(r, given) {
  out <- list()
  add <- function(nm, spec) if (!nm %in% given) out[[nm]] <<- spec
  if ("Duration (in seconds)" %in% names(r)) add("log_duration", nr_col("Duration (in seconds)"))
  os_col <- "MetaInfo_Operating System"
  if (os_col %in% names(r)) {
    os <- unique(r[[os_col]])
    os <- os[!is.na(os) & nzchar(trimws(os))]
    kind <- os_kind(os)
    add("mobile", nr_col(os_col, codes = stats::setNames(c(phone = 1, desktop = 0)[kind[kind %in% c("phone", "desktop")]],
                                                          os[kind %in% c("phone", "desktop")]),
                         unmatched = "missing"))
    dev <- unname(c(phone = "mobile", tablet = "tablet", desktop = "desktop", other = "unknown")[kind])
    ord <- order(match(dev, c("desktop", "mobile", "tablet", "unknown")))  # desktop is the reference
    add("device", nr_col(os_col, type = "categorical", blank = "unknown",
                         codes = stats::setNames(dev[ord], os[ord])))
  }
  if ("Q_DuplicateRespondent" %in% names(r)) {
    add("duplicate_flag", nr_col("Q_DuplicateRespondent", codes = c(true = 1, "TRUE" = 1, "1" = 1, false = 0, "FALSE" = 0, "0" = 0),
                                 blank = 0, unmatched = "missing"))
  }
  if ("StartDate" %in% names(r)) {
    add("start_hour_band", nr_col("StartDate"))
    add("weekend", nr_col("StartDate"))
  }
  out
}

# Operating-system strings from MetaInfo: phone, tablet, desktop or other.
os_kind <- function(os) {
  x <- tolower(os)
  ifelse(grepl("ipad|tablet", x), "tablet",
    ifelse(grepl("iphone|ipod|android|ios|windows phone|mobile", x), "phone",
      ifelse(grepl("windows|macintosh|mac os|os x|linux|cros|chrome os|ubuntu", x), "desktop", "other")))
}

# Persons are built from the statuses: warn if screen-outs were never known.
warn_screen_out_unknown <- function(w) {
  if (!identical(w$status_args$screen_out_source, "none")) return(invisible())
  cli::cli_warn(c("Screen-outs are unknown: Qualtrics records a response the survey flow ended early as finished, so any screen-outs are counted as complete.",
                  "i" = "Run {.fn nr_add_burden} with the survey's QSF before {.fn nr_map}, give {.code nr_status(screen_out = )} a column, or {.code screen_out = FALSE} if the survey has no screen-outs."),
                class = "nr_screen_out_unknown")
}

category_levels <- function(val, s) {
  if (s$type == "hour_band") return(c("12-17", "00-05", "06-11", "18-23"))
  if (!is.null(s$codes)) return(unique(c(as.character(s$codes), if (!is.null(s$blank)) as.character(s$blank))))
  tab <- table(val)
  names(tab)[order(-tab, names(tab))]
}

check_blocks <- function(blocks, cols) {
  if (!is.list(blocks) || is.null(names(blocks)) || any(!nzchar(names(blocks))) ||
      anyDuplicated(names(blocks)) || !all(vapply(blocks, is.character, TRUE))) {
    cli::cli_abort("{.arg blocks} must be a named list of export columns, one element per block, in survey order.")
  }
  if (any(names(blocks) %in% c("entry", "completion_only"))) {
    cli::cli_abort("Block names {.val entry} and {.val completion_only} are reserved.")
  }
  all_cols <- unlist(blocks, use.names = FALSE)
  miss <- setdiff(all_cols, cols)
  if (length(miss)) cli::cli_abort("Block map column{?s} not in the export: {.field {miss}}.")
  dup <- unique(all_cols[duplicated(all_cols)])
  if (length(dup)) cli::cli_abort("Column{?s} in more than one block: {.field {dup}}.")
  invisible(blocks)
}

# Realised burden from nr_add_burden() becomes predictors unless the user mapped them.
add_burden_predictors <- function(w) {
  if (is.null(w$burden) || is.null(w$persons)) return(w)
  for (p in intersect(c("realised_burden", "realised_share_loops"), names(w$burden))) {
    if (p %in% w$map$Predictor && w$map$Column[w$map$Predictor == p] != "(surveyBurden)") next
    v <- w$burden[[p]][match(w$persons$Response_Id, w$burden$Response_Id)]
    w$persons[[p]] <- v
    row <- tibble::tibble(Predictor = p, Column = "(surveyBurden)", Type = "numeric",
                          Transform = "none", Winsorise = p == "realised_burden",
                          Position = "completion_only", Scores = "prior,breakoff",
                          Weighted = TRUE, N_Missing_Scored = sum(is.na(v[w$persons$Score])))
    share <- attr(w$map, "weight_share")
    w$map <- rbind(w$map[w$map$Predictor != p, ], row)
    attr(w$map, "weight_share") <- share
  }
  w
}

report_map <- function(map, weights) {
  ref <- weights[!duplicated(weights$Predictor), ]
  ok <- map$Predictor[map$Weighted & grepl("prior", map$Scores, fixed = TRUE)]
  live <- ref$Predictor[ref$Evidence != "null"]
  if (!any(ok %in% live)) {
    cli::cli_abort(c("No mapped predictor has a non-null literature weight, so the prior score would be noise.",
                     "i" = "Predictors with a weight: {.val {live}}."))
  }
  share <- sum(abs(ref$Reference_Weight_Per_SD[ref$Predictor %in% ok])) /
    sum(abs(ref$Reference_Weight_Per_SD))
  n_ok <- sum(ref$Predictor %in% ok)
  cli::cli_inform("Matched {n_ok} of {nrow(ref)} weighted predictor{?s}, carrying {round(100 * share)}% of the total absolute reference weight.")
  fams <- setdiff(unique(ref$Family[ref$Evidence != "null"]),
                  unique(ref$Family[ref$Predictor %in% ok & ref$Evidence != "null"]))
  if (length(fams)) {
    cli::cli_inform("No mapped predictor with a non-null weight in: {unname(family_names[fams])}.")
  }
  share
}

# Question-to-block map from a QSF: a path or qsf_raw (read with
# surveyBurden::parse_qsf()), or a data frame with question_id and block_name.
qsf_question_map <- function(qsf) {
  if (is.data.frame(qsf)) {
    miss <- setdiff(c("question_id", "block_name"), names(qsf))
    if (length(miss)) cli::cli_abort("{.arg qsf} lacks column{?s} {.field {miss}}.")
    return(tibble::tibble(question_id = as.character(qsf$question_id),
                          block_name = trimws(as.character(qsf$block_name))))
  }
  if (!has_surveyburden()) {
    cli::cli_abort(c("Reading positions from a QSF file needs the surveyBurden package (>= 0.2.0).",
                     "i" = "Install it, or pass {.arg blocks} or {.code nr_col(position = )}."))
  }
  q <- surveyBurden::parse_qsf(qsf)
  tibble::tibble(question_id = as.character(q$question_id), block_name = trimws(as.character(q$block_name)))
}

# Block of each export column, from its ImportId (QID12, QID12_1, QID12_TEXT,
# 1_QID12 in loops, QID12#1_1 in side-by-side). Columns with no QID (embedded
# data, metadata) get NA. Columns whose QID is not in the map get NA and are
# listed in attr(, "unmatched").
qsf_positions <- function(dictionary, qmap) {
  qid <- regmatches(dictionary$Import_Id, regexpr("QID[0-9]+", dictionary$Import_Id))
  has <- !is.na(dictionary$Import_Id) & grepl("QID[0-9]+", dictionary$Import_Id)
  q <- rep(NA_character_, nrow(dictionary))
  q[has] <- qid
  pos <- qmap$block_name[match(q, qmap$question_id)]
  out <- stats::setNames(pos, dictionary$Column)
  attr(out, "unmatched") <- dictionary$Column[has & is.na(pos)]
  out
}
