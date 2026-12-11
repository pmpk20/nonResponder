#' Add the predictions to your own respondent data
#'
#' Joins the probability (and, by default, its rank and percentile) to any
#' respondent-level dataset by the Qualtrics response ID: the raw export, or a
#' cleaned file made from it. Every row of `data` is kept, in its order;
#' people who were not scored (break-offs, screen-outs, quality-check fails,
#' anyone not in the prediction) get blank columns.
#'
#' Given a file path, writes `<name>_with_nonresponse.csv` next to it (or to
#' `file`). A Qualtrics CSV export keeps its question-text and ImportId header
#' rows, so it can still be read with [nr_read_qualtrics()]; any other CSV is
#' read and written as a plain table, every value as text.
#'
#' @param pred An `nr_prediction` from [nr_predict()].
#' @param data A data frame, or the path to a CSV file.
#' @param by The column of `data` holding the Qualtrics response ID. `NULL`
#'   (default) looks for `ResponseId`, `response_id`, `ResponseID` or
#'   `Response_Id`.
#' @param columns Prediction columns to add (see the Column Guide of
#'   [nr_write()]); `"all"` adds every column except the IDs.
#' @param file Where to write the joined CSV. `NULL`: next to `data` if it is
#'   a path, else nothing is written.
#' @param overwrite Replace an existing output file.
#' @return The joined data frame (invisibly when a file is written).
#' @examples
#' \dontrun{
#' nr_append(pr, "wave1_export.csv")         # writes wave1_export_with_nonresponse.csv
#' joined <- nr_append(pr, my_clean_data, by = "response_id")
#' }
#' @export
nr_append <- function(pred, data, by = NULL,
                      columns = c("Probability_Of_Not_Responding_Next_Wave",
                                  "Rank_1_Is_Most_Likely_To_Respond", "Percentile"),
                      file = NULL, overwrite = FALSE) {
  if (!inherits(pred, "nr_prediction")) cli::cli_abort("{.arg pred} must be an {.cls nr_prediction} from {.fn nr_predict}.")
  tab <- pred$table
  if (identical(columns, "all")) columns <- setdiff(names(tab), c("ID", "Response_Id"))
  bad <- setdiff(columns, names(tab))
  if (length(bad)) cli::cli_abort("Not prediction column{?s}: {.val {bad}}.")
  hdr <- NULL
  if (is.character(data) && length(data) == 1) {
    if (!file.exists(data)) cli::cli_abort("File {.path {data}} does not exist.")
    if (is.null(file)) file <- paste0(sub("\\.csv$", "", data, ignore.case = TRUE), "_with_nonresponse.csv")
    raw <- utils::read.csv(data, header = FALSE, colClasses = "character", check.names = FALSE,
                           na.strings = character(0), fileEncoding = "UTF-8-BOM")
    row3 <- if (nrow(raw) >= 3) unlist(raw[3, ], use.names = FALSE) else character(0)
    n_hdr <- if (length(row3) && all(grepl('^\\{"ImportId"', row3) | !nzchar(row3))) 3L else 1L
    hdr <- raw[seq_len(n_hdr), , drop = FALSE]
    data <- raw[-seq_len(n_hdr), , drop = FALSE]
    names(data) <- unlist(hdr[1, ], use.names = FALSE)
    rownames(data) <- NULL
  }
  if (!is.data.frame(data)) cli::cli_abort("{.arg data} must be a data frame or a CSV file path.")
  if (is.null(by)) {
    by <- intersect(c("ResponseId", "response_id", "ResponseID", "Response_Id"), names(data))[1]
    if (is.na(by)) cli::cli_abort("No response ID column found in {.arg data}: name it with {.arg by}.")
  }
  if (!by %in% names(data)) cli::cli_abort("Column {.field {by}} (the {.arg by} column) is not in {.arg data}.")
  clash <- intersect(columns, names(data))
  if (length(clash)) cli::cli_abort("{.arg data} already has column{?s} {.field {clash}}.")
  m <- match(as.character(data[[by]]), tab$Response_Id)
  for (cl in columns) data[[cl]] <- tab[[cl]][m]
  cli::cli_inform("Added predictions to {sum(!is.na(m))} of {nrow(data)} row{?s}; the rest were not scored and are blank.")
  if (is.null(file)) return(data)
  if (file.exists(file) && !overwrite) {
    cli::cli_abort("{.path {file}} already exists; set {.code overwrite = TRUE} to replace.")
  }
  if (is.null(hdr)) {
    utils::write.csv(data, file, row.names = FALSE, na = "", fileEncoding = "UTF-8")
  } else {
    extra <- matrix(c(columns, rep("", length(columns) * (nrow(hdr) - 1))), nrow = nrow(hdr), byrow = TRUE)
    if (nrow(hdr) > 1) extra[2, ] <- columns
    top <- cbind(as.matrix(hdr), extra)
    body <- vapply(data, function(v) ifelse(is.na(v), "", as.character(v)), character(nrow(data)))
    if (!is.matrix(body)) body <- matrix(body, nrow = nrow(data))
    utils::write.table(rbind(top, body), file, sep = ",", row.names = FALSE, col.names = FALSE,
                       qmethod = "double", fileEncoding = "UTF-8")
  }
  invisible(data)
}
