#' Write predictions to CSV and a documented xlsx workbook
#'
#' Writes `<path>.csv` (the ranked table), `<path>_README.txt` (the caveat
#' that these are assumed rankings, not validated predictions, with the rate,
#' its source and the outcome definition) and `<path>.xlsx` with three tabs:
#' `Risk Scores` (the table, under a one-line caveat), `Column Guide` (what
#' each column means) and `About` (what the scores are, the rate and its
#' source, the benchmark rows behind it, the weights, the break-off model and
#' its fallbacks, exposure quality).
#'
#' @param pred An `nr_prediction` from [nr_predict()].
#' @param path File path without extension (a `.csv` or `.xlsx` ending is
#'   dropped). The folder must exist.
#' @param overwrite Replace existing files.
#' @param columns `"full"` (default): all columns, plus the workbook.
#'   `"minimal"`: a CSV with only `ID` and
#'   `Probability_Of_Not_Responding_Next_Wave`, plus the README; no workbook.
#' @return The file paths (CSV, workbook, README; no workbook for
#'   `"minimal"`), invisibly.
#' @examples
#' \dontrun{
#' nr_write(pr, "risk_scores")
#' nr_write(pr, "risk_scores", columns = "minimal")
#' }
#' @export
nr_write <- function(pred, path, overwrite = FALSE, columns = c("full", "minimal")) {
  if (!inherits(pred, "nr_prediction")) cli::cli_abort("{.arg pred} must be an {.cls nr_prediction} from {.fn nr_predict}.")
  columns <- tryCatch(match.arg(columns), error = function(e) {
    cli::cli_abort("{.arg columns} must be {.val full} or {.val minimal}.")
  })
  if (!is.character(path) || length(path) != 1 || !nzchar(path)) cli::cli_abort("{.arg path} must be one file path.")
  stem <- sub("\\.(csv|xlsx)$", "", path, ignore.case = TRUE)
  if (!dir.exists(dirname(stem))) cli::cli_abort("Folder {.path {dirname(stem)}} does not exist.")
  files <- paste0(stem, if (columns == "full") c(".csv", ".xlsx", "_README.txt") else c(".csv", "_README.txt"))
  readme <- files[length(files)]
  there <- files[file.exists(files)]
  if (length(there) && !overwrite) {
    cli::cli_abort("{.path {there}} already exist{?s/}; set {.code overwrite = TRUE} to replace.")
  }
  tab <- if (columns == "full") pred$table else
    pred$table[, c("ID", "Probability_Of_Not_Responding_Next_Wave")]
  utils::write.csv(tab, files[1], row.names = FALSE, na = "", fileEncoding = "UTF-8")
  con <- file(readme, open = "w", encoding = "UTF-8")
  writeLines(readme_lines(pred, basename(files[1])), con)
  close(con)
  if (columns == "minimal") return(invisible(files))
  wb <- openxlsx::createWorkbook()
  bold <- openxlsx::createStyle(textDecoration = "bold")
  openxlsx::addWorksheet(wb, "Risk Scores")
  openxlsx::writeData(wb, "Risk Scores", paste(
    "Assumed probabilities of not responding to the next wave, to plan fieldwork:",
    "not validated predictions. See the About tab."), startRow = 1)
  openxlsx::writeData(wb, "Risk Scores", pred$table, startRow = 3, headerStyle = bold)
  openxlsx::freezePane(wb, "Risk Scores", firstActiveRow = 4)
  openxlsx::addWorksheet(wb, "Column Guide")
  openxlsx::writeData(wb, "Column Guide", column_guide(names(pred$table)), headerStyle = bold)
  openxlsx::setColWidths(wb, "Column Guide", 1:2, c(40, 120))
  openxlsx::addWorksheet(wb, "About")
  row <- 1
  for (blk in about_tables(pred)) {
    openxlsx::writeData(wb, "About", blk$title, startRow = row)
    openxlsx::addStyle(wb, "About", bold, rows = row, cols = 1)
    openxlsx::writeData(wb, "About", blk$table, startRow = row + 1, headerStyle = bold)
    row <- row + nrow(blk$table) + 3
  }
  openxlsx::setColWidths(wb, "About", 1:2, c(32, 110))
  openxlsx::saveWorkbook(wb, files[2], overwrite = TRUE)
  invisible(files)
}

# Plain-text caveat written next to the CSV, which cannot carry one itself.
readme_lines <- function(pred, csv_name) {
  r <- pred$rate
  out_def <- c(no_complete = "did not complete the next wave", no_record = "left no next-wave record")
  c(sprintf("About %s", csv_name),
    "",
    paste("These are assumed risk rankings set to an assumed overall level, not validated predictions.",
          "Without next-wave outcomes they cannot be estimated; use them to plan fieldwork and score",
          "them with nr_evaluate() once the next wave arrives."),
    "",
    sprintf("Outcome: %s (%s)", pred$outcome, out_def[[pred$outcome]]),
    sprintf("Assumed rate: %.3f%s", r$rate, if (is.na(r$low)) "" else paste0(" (range ", range_text(r), ")")),
    sprintf("Rate source: %s", r$rate_source),
    sprintf("Score basis: %s", pred$basis),
    "",
    "The workbook with the same name (.xlsx) explains every column and how the scores were made.",
    sprintf("Created %s by nonResponder %s.", format(pred$created), pred$version))
}

column_guide <- function(cols) {
  g <- c(
    ID = "Participant ID used to link waves.",
    Response_Id = "Qualtrics ResponseId of the wave-1 complete.",
    Panel = "Panel or provider. The prior score has no panel weight, so compare it within panel.",
    Probability_Of_Not_Responding_Next_Wave = "Assumed probability of not responding to the next wave (see Outcome_Definition): the mix of the two scores, mean-matched to the assumed rate. An assumption to plan fieldwork, not a validated prediction.",
    Rank_1_Is_Most_Likely_To_Respond = "Rank of the probability; 1 = lowest probability of not responding.",
    Percentile = "Percentile of the probability: 0 lowest risk, 100 highest.",
    Probability_Prior = "Score B: literature-weighted prior score, mean-matched to the assumed rate.",
    Probability_Breakoff_Transfer = "Score A: this wave's break-off hazard transferred to next-wave nonresponse, mean-matched to the assumed rate. Experimental. Blank when not computed (see Score_Basis).",
    Rank_Difference_Prior_Vs_Breakoff = "Rank under the prior score minus rank under the break-off score (rank 1 = lowest risk). Large values mean the two scores disagree.",
    Probability_At_Rate_Low = "Rate scenario: the mixed probability if the overall rate were the low end of the benchmark range. Shows dependence on the level only; excludes uncertainty in weights, transfer and model form.",
    Probability_At_Rate_High = "Rate scenario: as above at the high end of the benchmark range.",
    Contribution_Demographic = "Contribution of demographic predictors to the prior score's linear index (log-odds, centred). The four contributions add up to the index.",
    Contribution_Paradata = "Contribution of paradata predictors to the prior score's linear index.",
    Contribution_Commitment = "Contribution of commitment predictors to the prior score's linear index.",
    Contribution_Burden = "Contribution of burden predictors to the prior score's linear index.",
    Rate_Used = "Assumed overall next-wave nonresponse rate: the mean of every probability column above.",
    Rate_Source = "Where the assumed rate comes from (benchmark rows or a stated judgement).",
    Outcome_Definition = "no_complete: did not complete the next wave; no_record: left no next-wave record.",
    Mix_Weight = "Weight of the break-off score in the mix (0 = prior only).",
    Score_Basis = "How the main probability was made, and why the break-off score is missing if it is.")
  tibble::tibble(Column = cols, Meaning = unname(g[cols]))
}

about_tables <- function(pred) {
  r <- pred$rate
  A <- pred$breakoff
  B <- pred$prior
  kv <- function(...) {
    x <- c(...)
    tibble::tibble(Item = names(x), Detail = unname(x))
  }
  out_def <- c(no_complete = "did not complete the next wave", no_record = "left no next-wave record")
  a_txt <- if (identical(A$status, "ok")) {
    d <- A$diagnostics
    sprintf("Computed from %s periods: %d starters, %d break-offs, %d parameters (%.1f events per parameter).",
            d$source, d$starters, d$events, d$parameters, d$events_per_parameter)
  } else paste("Not computed:", A$reason)
  main <- kv(
    "What this is" = paste("Assumed probabilities that each wave-1 completer will not respond to the next wave.",
      "Without next-wave outcomes these cannot be estimated: the scores are assumed rankings set to an assumed",
      "overall rate, to plan fieldwork and to be scored with nr_evaluate() once the next wave arrives.",
      "They are not validated predictions."),
    "Outcome" = sprintf("%s (%s)", pred$outcome, out_def[[pred$outcome]]),
    "Assumed rate" = sprintf("%.3f", r$rate),
    "Rate source" = r$rate_source,
    "Rate range" = if (is.na(r$low)) "none given" else range_text(r),
    "Calibration" = "Mean matching to an assumed rate, not calibration against outcomes: one intercept shift per score; ranks and slopes unchanged.",
    "Mix" = sprintf("p = %.2f x break-off transfer + %.2f x prior. A heuristic with no evidence that it beats either component.",
                    pred$mix, 1 - pred$mix),
    "Score basis" = pred$basis,
    "Prior score (B)" = sprintf("%d predictors; direction-only rows use U = %.3f log-odds per SD (a convention, not an estimate). No panel weight: compare within panel.",
                                nrow(B$terms), B$unit_weight),
    "Break-off transfer score (A)" = paste(a_txt, "Experimental: assumes what predicts leaving this wave also predicts not returning; completers are survivors of that trait, and panel effects may not carry over."),
    "Completers scored" = as.character(nrow(pred$table)),
    "Package" = paste("nonResponder", pred$version),
    "Created" = format(pred$created))
  q <- if (identical(A$status, "ok")) A$diagnostics$quality else NULL
  if (!is.null(q)) {
    main <- rbind(main, kv("Exposure quality" = sprintf(
      "Respondents with unresolved loops %d, unresolved branches %d, routing conflicts %d; share of break-offs affected %.1f%%.",
      q$n_unresolved_loops, q$n_unresolved_branches, q$n_routing_conflicts, 100 * q$share_breakoffs_affected)))
  }
  out <- list(list(title = "About these risk scores", table = main))
  if (!is.null(r$rows)) out[[length(out) + 1]] <- list(title = "Benchmark rows behind the rate", table = r$rows)
  out[[length(out) + 1]] <- list(title = "Prior score weights", table = B$terms)
  if (identical(A$status, "ok")) {
    out[[length(out) + 1]] <- list(title = "Break-off hazard coefficients", table = A$coefficients)
    out[[length(out) + 1]] <- list(title = "Break-off periods", table = A$periods)
    if (nrow(A$dropped)) out[[length(out) + 1]] <- list(title = "Break-off terms not used", table = A$dropped)
  }
  out[[length(out) + 1]] <- list(title = "Predictor map", table = pred$map)
  out
}
