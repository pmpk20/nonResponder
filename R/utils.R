`%||%` <- function(a, b) if (is.null(a)) b else a

family_names <- c(D = "Demographic", P = "Paradata", C = "Commitment", B = "Burden")

check_wave <- function(w, need = character(0)) {
  if (!inherits(w, "nr_wave")) {
    cli::cli_abort("{.arg w} must be an {.cls nr_wave} from {.fn nr_read_qualtrics}.")
  }
  if ("status" %in% need && is.null(w$status)) cli::cli_abort("Run {.fn nr_status} first.")
  if ("persons" %in% need && is.null(w$persons)) cli::cli_abort("Run {.fn nr_map} first.")
  invisible(w)
}

# surveyBurden 0.2.0 or later, with respondent_burden(by = "block") (it
# replaced realised_exposure() within 0.2.0, so the version alone cannot tell).
has_surveyburden <- function() {
  requireNamespace("surveyBurden", quietly = TRUE) &&
    utils::packageVersion("surveyBurden") >= "0.2.0" &&
    "respondent_burden" %in% getNamespaceExports("surveyBurden") &&
    "by" %in% names(formals(getExportedValue("surveyBurden", "respondent_burden")))
}
