new_nr_wave <- function(responses, dictionary, status = NULL, persons = NULL, id) {
  stopifnot(tibble::is_tibble(responses), tibble::is_tibble(dictionary),
            is.character(id), length(id) == 1)
  structure(list(responses = responses, dictionary = dictionary, status = status,
                 persons = persons, id = id), class = "nr_wave")
}

#' @export
print.nr_wave <- function(x, ...) {
  cat(sprintf("<nr_wave> %d responses, %d columns, participant ID column '%s'\n",
              nrow(x$responses), ncol(x$responses), x$id))
  if (!is.null(x$status)) {
    tab <- table(factor(x$status$Status, levels = c("complete", "breakoff",
      "no_consent", "screen_out", "preview", "test", "spam")))
    cat("Status:", paste(sprintf("%s %d", names(tab), tab), collapse = ", "), "\n")
    cat(sprintf("Completers kept: %d\n", sum(x$status$Kept & x$status$Status == "complete")))
    if ("Invited" %in% names(x$status)) {
      cat(sprintf("Completers to score (kept and invited): %d\n",
                  sum(x$status$Kept & x$status$Invited & x$status$Status == "complete")))
    }
  }
  if (!is.null(x$persons)) {
    cat(sprintf("Mapped predictors: %s\n", paste(x$map$Predictor, collapse = ", ")))
  }
  invisible(x)
}
