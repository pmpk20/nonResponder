#' Describe how an export column becomes a predictor
#'
#' Used inside [nr_map()]. A bare column name is shorthand for `nr_col(column)`.
#'
#' @param column Name of the export column.
#' @param codes Optional lookup from export values to the coding: a named
#'   numeric vector for binary and ordinal predictors (e.g.
#'   `c(Female = 1, Male = 0)`), or a named character vector giving the level
#'   of each value for a categorical predictor (the first level is the
#'   reference). For a numeric predictor, `codes` only adds mappings for text
#'   values (e.g. `c("16 years old" = 16)`): every other value that reads as a
#'   number is used as that number.
#' @param missing Export values that mean refused, not asked or unknown. Blank
#'   cells are missing unless `blank` is given. Missing values are set to the
#'   sample mean in the prior score and get a missing indicator in the
#'   break-off score.
#' @param blank The coding of blank (empty or `NA`) cells, for a column where
#'   blank means something, e.g. `blank = 0` for a Qualtrics flag that is
#'   either `"true"` or blank. `NULL` (default): blank cells are missing.
#' @param unmatched A value that is in neither `codes` nor `missing` (nor, for
#'   a numeric predictor, a number): `"error"` (default) or `"missing"`.
#' @param position Where the predictor was measured: `"entry"` (before the
#'   first question), `"completion_only"` (at the end, or a whole-interview
#'   measure such as total duration), or the name of the block that asks it (a
#'   name in the `blocks` map of [nr_map()], or a QSF block name with
#'   [nr_add_burden()]). If `NULL`: the block map, then the recipe.
#' @param type For predictors not in [nr_recipes]: `"numeric"`, `"binary"`,
#'   `"ordinal"`, `"categorical"`, `"hour_band"` or `"weekend"`.
#' @param transform `"none"`, `"log"` or `"log1p"`, applied after coding.
#' @param winsorise Winsorise at the 1st and 99th percentiles, after the
#'   transform.
#' @param scores `"prior"`, `"breakoff"` or both. Default: both for predictors
#'   with a literature weight, the break-off score only otherwise.
#' @return An object of class `nr_col`.
#' @examples
#' nr_col("Gender", codes = c(Female = 1, Male = 0), unmatched = "missing")
#' nr_col("Age", codes = c("16 years old" = 16), missing = "Prefer not to say")
#' nr_col("Q_DuplicateRespondent", type = "binary", codes = c(true = 1), blank = 0)
#' @export
nr_col <- function(column, codes = NULL, missing = character(0), blank = NULL,
                   unmatched = c("error", "missing"), position = NULL, type = NULL,
                   transform = NULL, winsorise = NULL, scores = NULL) {
  unmatched <- match.arg(unmatched)
  if (!is.character(column) || length(column) != 1 || !nzchar(column)) {
    cli::cli_abort("{.arg column} must be one column name.")
  }
  if (!is.null(type)) type <- match.arg(type, c("numeric", "binary", "ordinal", "categorical", "hour_band", "weekend"))
  if (!is.null(transform)) transform <- match.arg(transform, c("none", "log", "log1p"))
  if (!is.null(scores)) scores <- match.arg(scores, c("prior", "breakoff"), several.ok = TRUE)
  if (!is.null(position) && (!is.character(position) || length(position) != 1 || !nzchar(position))) {
    cli::cli_abort("{.arg position} must be {.val entry}, {.val completion_only} or a block name.")
  }
  if (!is.null(codes) && (is.null(names(codes)) || anyDuplicated(names(codes)))) {
    cli::cli_abort("{.arg codes} must be a named vector with one name per export value.")
  }
  if (!is.null(codes) && any(!nzchar(trimws(names(codes))))) {
    cli::cli_abort("{.arg codes} cannot name a blank value: use {.arg blank} to code blank cells.")
  }
  if (!is.null(blank) && (length(blank) != 1 || is.na(blank) || !(is.numeric(blank) || is.character(blank)))) {
    cli::cli_abort("{.arg blank} must be one number (or one level, for a categorical predictor), or {.code NULL}.")
  }
  structure(list(column = column, codes = codes, missing = as.character(missing), blank = blank,
                 unmatched = unmatched, position = position, type = type,
                 transform = transform, winsorise = winsorise, scores = scores),
            class = "nr_col")
}

# Code one column for one predictor. Returns numeric (character for categorical).
code_values <- function(x, spec, name) {
  x <- as.character(x)
  u <- unique(x)
  raw <- trimws(u)[match(x, u)]   # trim each distinct value once
  is_blank <- is.na(raw) | !nzchar(raw)
  blank_coded <- !is.null(spec$blank)
  miss <- (is_blank & !blank_coded) | raw %in% spec$missing
  type <- spec$type
  if (blank_coded && type %in% c("hour_band", "weekend")) {
    cli::cli_abort("{.val {name}}: {.arg blank} cannot be used with a {type} predictor.")
  }
  if (blank_coded && type != "categorical" && is.na(suppressWarnings(as.numeric(spec$blank)))) {
    cli::cli_abort("{.val {name}}: {.arg blank} must be a number for a {type} predictor, not {.val {spec$blank}}.")
  }
  if (type %in% c("hour_band", "weekend")) {
    tm <- rep(NA_real_, length(raw))
    if (any(!miss)) tm[!miss] <- parse_time(raw[!miss], spec$column)
    lt <- as.POSIXlt(.POSIXct(tm, tz = "UTC"))
    if (type == "weekend") return(ifelse(miss, NA_real_, as.numeric(lt$wday %in% c(0, 6))))
    band <- cut(lt$hour, c(-1, 5, 11, 17, 23), labels = c("00-05", "06-11", "12-17", "18-23"))
    return(ifelse(miss, NA_character_, as.character(band)))
  }
  if (type == "categorical") {
    val <- if (is.null(spec$codes)) raw else unname(as.character(spec$codes)[match(raw, names(spec$codes))])
  } else if (!is.null(spec$codes)) {
    val <- unname(as.numeric(spec$codes)[match(raw, names(spec$codes))])
    # numeric: codes add text mappings; anything else that is a number stays one
    if (type == "numeric") {
      todo <- is.na(val)
      val[todo] <- suppressWarnings(as.numeric(raw[todo]))
    }
  } else {
    r2 <- raw
    if (type == "binary") {
      up <- toupper(raw)
      r2 <- ifelse(up %in% c("TRUE", "YES"), "1", ifelse(up %in% c("FALSE", "NO"), "0", raw))
    }
    val <- suppressWarnings(as.numeric(r2))
  }
  bad <- !miss & !is_blank & is.na(val)
  if (any(bad) && spec$unmatched == "error") {
    vals <- unique(raw[bad])
    hint <- if (type == "numeric") {
      paste("Add text that means unknown (e.g. {.val Prefer not to say}) to {.arg missing}, map text",
            "to numbers with {.arg codes} (e.g. {.code codes = c(\"16 years old\" = 16)}; other numbers",
            "are still read as numbers), or set {.code unmatched = \"missing\"}.")
    } else {
      "Add the value(s) to {.arg codes} or {.arg missing}, or set {.code unmatched = \"missing\"}."
    }
    cli::cli_abort(c("Cannot code {.field {spec$column}} for {.val {name}}: value{?s} {.val {vals}}.",
                     "i" = hint))
  }
  val[miss | bad] <- NA
  if (blank_coded) {
    val[is_blank & !raw %in% spec$missing] <- if (type == "categorical") as.character(spec$blank) else as.numeric(spec$blank)
  }
  if (type == "binary" && any(!is.na(val) & !val %in% c(0, 1))) {
    cli::cli_abort("{.val {name}} is binary: code it 0/1 (values found: {.val {unique(val[!is.na(val)])}}).")
  }
  if (type != "categorical") val <- apply_transform(val, spec$transform, name)
  val
}

apply_transform <- function(v, transform, name) {
  if (identical(transform, "log")) {
    if (any(v <= 0, na.rm = TRUE)) cli::cli_abort("{.val {name}}: a log transform needs positive values.")
    return(log(v))
  }
  if (identical(transform, "log1p")) {
    if (any(v < 0, na.rm = TRUE)) cli::cli_abort("{.val {name}}: a log1p transform needs values of 0 or more.")
    return(log1p(v))
  }
  v
}

# Parse date-times. ISO formats are tried first. For slashed dates, day/month
# and month/day are both tried; if both read every value but give different
# times, the column is ambiguous and is an error rather than a silent guess.
parse_time <- function(x, column) {
  try_fmt <- function(f) as.numeric(as.POSIXct(x, format = f, tz = "UTC"))
  for (f in c("%Y-%m-%d %H:%M:%S", "%Y-%m-%dT%H:%M:%S", "%Y-%m-%d %H:%M")) {
    t <- try_fmt(f)
    if (!anyNA(t)) return(t)
  }
  for (hm in c("%H:%M:%S", "%H:%M")) {
    dm <- try_fmt(paste("%d/%m/%Y", hm))
    md <- try_fmt(paste("%m/%d/%Y", hm))
    ok_dm <- !anyNA(dm)
    ok_md <- !anyNA(md)
    if (ok_dm && ok_md && !isTRUE(all.equal(dm, md))) {
      cli::cli_abort(c("{.field {column}} is ambiguous: every date reads as both day/month and month/day (e.g. {.val {x[1]}}).",
                       "i" = "Convert it to ISO ({.val 2026-05-01 09:30:00}) before reading."))
    }
    if (ok_dm) return(dm)
    if (ok_md) return(md)
  }
  cli::cli_abort("Cannot read {.field {column}} as date-times (e.g. {.val {x[1]}}); use ISO {.val 2026-05-01 09:30:00}.")
}
