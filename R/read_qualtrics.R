#' Read a Qualtrics export into an nr_wave
#'
#' Accepts the current CSV export (column names, question text, ImportId row),
#' the legacy two-row export (an old `ResponseID` column is renamed
#' `ResponseId`), or an already-imported data frame (for example
#' from `qualtRics::fetch_survey()`). Values are kept as character; original
#' column names are kept. Take the export after Qualtrics has closed partial
#' responses: responses still in progress are not in a standard export.
#'
#' @param x Path to a Qualtrics CSV, or a data frame.
#' @param id Name of the column holding the participant ID used to link waves.
#' @return An `nr_wave` object.
#' @examples
#' f <- system.file("extdata", "nr_example_qualtrics.csv", package = "nonResponder")
#' w <- nr_read_qualtrics(f, id = "ID")
#' w
#' @export
nr_read_qualtrics <- function(x, id) {
  if (is.data.frame(x)) {
    resp <- tibble::as_tibble(lapply(x, as.character), .name_repair = "minimal")
    dict <- tibble::tibble(Column = names(resp), Import_Id = NA_character_,
                           Label = NA_character_, Position = seq_along(resp))
  } else {
    if (!is.character(x) || length(x) != 1 || !file.exists(x)) {
      cli::cli_abort("{.arg x} must be a data frame or an existing CSV file.")
    }
    raw <- read_csv_text(x)
    if (nrow(raw) < 2 || !any(c("ResponseId", "ResponseID") %in% unlist(raw[1, ]))) {
      cli::cli_abort("{.file {x}} does not look like a Qualtrics export (no {.field ResponseId} column in row 1).")
    }
    nms <- unlist(raw[1, ], use.names = FALSE)
    row3 <- if (nrow(raw) >= 3) unlist(raw[3, ], use.names = FALSE) else character(0)
    has_import <- length(row3) > 0 && all(grepl('^\\{"ImportId"', row3) | !nzchar(row3))
    n_hdr <- if (has_import) 3L else 2L
    imp <- if (has_import) {
      ifelse(nzchar(row3), sub('^\\{"ImportId":"([^"]*)".*$', "\\1", row3), NA_character_)
    } else {
      NA_character_
    }
    dict <- tibble::tibble(Column = nms, Import_Id = imp,
                           Label = unlist(raw[2, ], use.names = FALSE),
                           Position = seq_along(nms))
    body <- raw[-seq_len(n_hdr), , drop = FALSE]
    names(body) <- nms
    rownames(body) <- NULL
    resp <- tibble::as_tibble(body, .name_repair = "minimal")
  }
  if (!"ResponseId" %in% names(resp) && "ResponseID" %in% names(resp)) {
    cli::cli_inform("Renamed the old-style {.field ResponseID} column to {.field ResponseId}.")
    names(resp)[names(resp) == "ResponseID"] <- "ResponseId"
    dict$Column[dict$Column == "ResponseID"] <- "ResponseId"
    if (identical(id, "ResponseID")) id <- "ResponseId"
  }
  if (!id %in% names(resp)) cli::cli_abort("ID column {.field {id}} is not in the export.")
  if (!"ResponseId" %in% names(resp)) cli::cli_abort("The export has no {.field ResponseId} column.")
  new_nr_wave(resp, dict, id = id)
}

# Every cell as text, blanks kept as "", nothing trimmed or converted (as
# utils::read.csv(colClasses = "character", na.strings = character(0),
# strip.white = FALSE) gives, about ten times faster).
read_csv_text <- function(x) {
  raw <- data.table::fread(x, header = FALSE, sep = ",", quote = "\"", colClasses = "character",
                           na.strings = NULL, strip.white = FALSE, encoding = "UTF-8",
                           fill = TRUE, showProgress = FALSE, data.table = FALSE)
  # fread keeps a quoted field's doubled quotes ("") and its CRLF line breaks
  # as they are in the file; read.csv decodes "" to " and CRLF to LF.
  raw[] <- lapply(raw, function(v) {
    v[is.na(v)] <- ""
    q <- grepl("\"\"", v, fixed = TRUE)
    if (any(q)) v[q] <- gsub("\"\"", "\"", v[q], fixed = TRUE)
    r <- grepl("\r\n", v, fixed = TRUE)
    if (any(r)) v[r] <- gsub("\r\n", "\n", v[r], fixed = TRUE)
    v
  })
  names(raw) <- paste0("V", seq_along(raw))
  raw
}
