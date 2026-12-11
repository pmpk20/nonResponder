#' Literature-weighted prior score (score B)
#'
#' For each completer to be scored: continuous predictors winsorised at the
#' 1st and 99th percentiles, missing values set to the sample mean, every
#' predictor standardised over the completers. Each predictor's weight per SD
#' is computed in this sample: the natural-unit effect in [nr_weights] times
#' the predictor's SD (rows already "per SD" are used as they are), so a
#' per-year effect stays a per-year effect. Direction-only rows get the unit
#' weight U (the median absolute per-SD weight of the effect rows used) with
#' the published sign: a convention, not an estimate. Null rows get 0.
#' Zero-variance predictors are dropped with a message. Panel has no published
#' weight, so compare this score within panel.
#'
#' @param w An `nr_wave` after [nr_map()].
#' @param outcome `"no_complete"` or `"no_record"`.
#' @param weights Weight table, default [nr_weights].
#' @return An `nr_score_prior` object: `eta` (centred linear index, log-odds),
#'   `ids`, `families` (sub-scores that add up to `eta`), `terms`,
#'   `unit_weight`, `dropped`, and `z` (the standardised predictors, one
#'   column per term, rows as `ids`; used by [nr_evaluate()] and [nr_update()]).
#' @examples
#' f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
#' w <- nr_status(nr_read_qualtrics(f, id = "ID"), consent = "Consent")
#' w <- nr_map(w, age = "Age", mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0),
#'                                            unmatched = "missing"))
#' s <- nr_score_prior(w)
#' s$terms
#' @export
nr_score_prior <- function(w, outcome = "no_complete", weights = nonResponder::nr_weights) {
  check_wave(w, c("status", "persons"))
  outcome <- match.arg(outcome, c("no_complete", "no_record"))
  wt <- weights[weights$Outcome == outcome, ]
  if (!nrow(wt)) cli::cli_abort("{.arg weights} has no rows for outcome {.val {outcome}}.")
  m <- w$map
  use <- m$Predictor[grepl("prior", m$Scores, fixed = TRUE) & m$Predictor %in% wt$Predictor]
  P <- w$persons[w$persons$Score, ]
  if (nrow(P) < 2) cli::cli_abort("At least two completers are needed to score.")
  X <- list(); lims <- list(); sd_obs <- list(); dropped <- character(0)
  for (nm in use) {
    v <- as.numeric(P[[nm]])
    lim <- c(NA_real_, NA_real_)
    if (all(is.na(v))) { dropped <- c(dropped, nm); next }
    if (isTRUE(m$Winsorise[m$Predictor == nm])) {
      lim <- stats::quantile(v, c(0.01, 0.99), na.rm = TRUE, names = FALSE)
      v <- pmin(pmax(v, lim[1]), lim[2])
    }
    s_obs <- stats::sd(v, na.rm = TRUE)
    if (is.na(s_obs) || s_obs == 0) { dropped <- c(dropped, nm); next }
    v[is.na(v)] <- mean(v, na.rm = TRUE)
    X[[nm]] <- v
    sd_obs[[nm]] <- s_obs
    lims[[nm]] <- lim
  }
  if (length(dropped)) {
    cli::cli_inform("Dropped from the prior score (no variation among completers): {.val {dropped}}.")
  }
  if (!length(X)) cli::cli_abort("No predictor of the prior score varies among the completers.")
  t <- wt[match(names(X), wt$Predictor), ]
  # SD of observed values: mean imputation would shrink it and inflate
  # per-natural-unit effects of "per SD" rows.
  sdx <- unlist(sd_obs[names(X)])
  mx <- vapply(X, mean, 0)
  w_sd <- ifelse(t$Evidence == "effect",
                 ifelse(t$Effect_Unit == "per SD", t$Effect, t$Effect * sdx), 0)
  eff <- t$Evidence == "effect"
  U <- if (any(eff)) stats::median(abs(w_sd[eff])) else
    stats::median(abs(wt$Reference_Weight_Per_SD[wt$Evidence == "effect"]))
  dir <- t$Evidence == "direction"
  w_sd[dir] <- t$Direction[dir] * U
  Z <- sweep(sweep(do.call(cbind, X), 2, mx, `-`), 2, sdx, `/`)
  contrib <- sweep(Z, 2, w_sd, `*`)
  eta <- unname(rowSums(contrib))
  fam <- lapply(names(family_names), function(f) unname(rowSums(contrib[, t$Family == f, drop = FALSE])))
  names(fam) <- unname(family_names)
  terms <- tibble::tibble(Predictor = names(X), Family = unname(family_names[t$Family]),
                          Evidence = t$Evidence, Effect = t$Effect, Effect_Unit = t$Effect_Unit,
                          Mean = unname(mx), Sd = unname(sdx), Weight_Per_SD = unname(w_sd),
                          Beta_Per_Unit = unname(w_sd / sdx),
                          Winsor_Low = vapply(lims, `[`, 0, 1), Winsor_High = vapply(lims, `[`, 0, 2),
                          Citation = t$Citation)
  structure(list(kind = "prior", status = "ok", outcome = outcome, eta = eta,
                 ids = P[, c("Response_Id", "Participant_Id")],
                 families = tibble::as_tibble(fam), terms = terms, unit_weight = U,
                 dropped = dropped, z = Z),
            class = c("nr_score_prior", "nr_score"))
}

#' @export
print.nr_score <- function(x, ...) {
  lab <- if (identical(x$kind, "prior")) "Prior score (B)" else "Break-off transfer score (A)"
  if (!identical(x$status, "ok")) {
    cat(sprintf("<nr_score> %s not computed: %s\n", lab, x$reason))
    return(invisible(x))
  }
  cat(sprintf("<nr_score> %s for %d completers; linear index SD %.3f\n",
              lab, length(x$eta), stats::sd(x$eta)))
  invisible(x)
}
