#' Update the prior weights with observed next-wave outcomes
#'
#' Combines the literature prior in `weights` (`Prior_Mean`, `Prior_SD`,
#' `Prior_Unit`) with one or more scored waves whose next-wave outcomes are
#' known. The model is a logistic regression of nonresponse on the mapped
#' prior-score predictors with a separate intercept per survey (so different
#' overall levels do not leak into the weights) and the prior as a normal
#' distribution on each weight. It returns the posterior mode and an
#' approximate posterior SD (Laplace approximation), written back into a
#' weight table that [nr_predict()] can use directly, and that can be updated
#' again when the next wave arrives.
#'
#' One survey is a thin basis for changing weights that other surveys will
#' use: a single panel's quirks would be learned as if they were general. With
#' one survey `nr_update()` warns; treat the result as a sensitivity analysis
#' and pool several surveys (pass them together) before changing defaults.
#'
#' Weights are updated only for the prediction's outcome definition; for
#' stage-specific weights, score with `outcome = "no_record"` and update with
#' an outcome of not starting. Predictors not mapped in any wave keep their
#' prior. Direction-only rows enter with prior mean `Direction * U` per SD (U
#' from the first wave's prior score).
#'
#' @param pred An `nr_prediction` from [nr_predict()], or a list of them (one
#'   per survey or wave).
#' @param outcomes A data frame of outcomes as in [nr_evaluate()], or a list
#'   of them in the same order as `pred`.
#' @param weights Weight table to update, default [nr_weights].
#' @param id_col,outcome_col,ineligible,issued As in [nr_evaluate()]; the
#'   same column names are used for every survey.
#' @param intercept_sd Prior SD of each survey's intercept (log-odds).
#' @return An `nr_update`: `weights` (the updated table), `changes` (prior and
#'   posterior per updated predictor), `intercepts`, `n` and `surveys`.
#' @examples
#' \dontrun{
#' up <- nr_update(pr, outcomes, issued = "Issued")
#' up$changes
#' pr2 <- nr_predict(w2, rate = r, weights = up$weights)
#' # pool several surveys
#' up <- nr_update(list(pr_a, pr_b), list(out_a, out_b))
#' }
#' @export
nr_update <- function(pred, outcomes, weights = nonResponder::nr_weights, id_col = "ID",
                      outcome_col = "Did_Not_Respond", ineligible = NULL, issued = NULL,
                      intercept_sd = 10) {
  if (inherits(pred, "nr_prediction")) pred <- list(pred)
  if (is.data.frame(outcomes)) outcomes <- list(outcomes)
  if (!is.list(pred) || !length(pred) || !all(vapply(pred, inherits, TRUE, "nr_prediction"))) {
    cli::cli_abort("{.arg pred} must be an {.cls nr_prediction} or a list of them.")
  }
  if (!is.list(outcomes) || length(outcomes) != length(pred)) {
    cli::cli_abort("Give one {.arg outcomes} data frame per prediction ({length(pred)}).")
  }
  oc <- unique(vapply(pred, function(p) p$outcome, ""))
  if (length(oc) != 1) cli::cli_abort("All predictions must use the same outcome definition.")
  for (p in pred) if (is.null(p$prior$z)) {
    cli::cli_abort("A prediction has no standardised predictors: rescore it with {.fn nr_predict} from this version.")
  }
  wt <- weights[weights$Outcome == oc, ]
  # Assemble one design: per survey, predictors in the prior's unit.
  vars <- unique(unlist(lapply(pred, function(p) p$prior$terms$Predictor)))
  vars <- vars[vars %in% wt$Predictor]
  if (!length(vars)) cli::cli_abort("No mapped predictor has a row in {.arg weights}.")
  rows <- wt[match(vars, wt$Predictor), ]
  per_sd <- rows$Prior_Unit == "per SD"
  X <- list(); y <- list(); s_id <- list()
  for (k in seq_along(pred)) {
    p <- pred[[k]]
    a <- align_outcomes(p, outcomes[[k]], id_col, outcome_col, ineligible, issued)
    r <- match(a$table$Response_Id, p$prior$ids$Response_Id)
    if (anyNA(r)) cli::cli_abort("Prediction {k}: table rows do not match its prior score.")
    z <- p$prior$z[r, , drop = FALSE]
    tm <- p$prior$terms
    x <- matrix(0, length(r), length(vars), dimnames = list(NULL, vars))
    for (j in seq_along(vars)) {
      v <- vars[j]
      if (!v %in% colnames(z)) next   # not mapped here: centred value 0, no information
      x[, j] <- if (per_sd[j]) z[, v] else z[, v] * tm$Sd[tm$Predictor == v]
    }
    X[[k]] <- x; y[[k]] <- a$y; s_id[[k]] <- rep(k, length(a$y))
  }
  X <- do.call(rbind, X); y <- unlist(y); s_id <- unlist(s_id)
  S <- length(pred)
  m0 <- rows$Prior_Mean
  dir <- is.na(m0) & rows$Evidence == "direction"
  m0[dir] <- rows$Direction[dir] * pred[[1]]$prior$unit_weight
  m0[is.na(m0)] <- 0
  sd0 <- rows$Prior_SD
  if (anyNA(sd0) || any(sd0 <= 0)) cli::cli_abort("{.arg weights} needs a positive {.field Prior_SD} for {.val {vars[is.na(sd0) | sd0 <= 0]}}.")
  D <- cbind(outer(s_id, seq_len(S), `==`) * 1, X)
  pm <- c(rep(0, S), m0); pp <- c(rep(1 / intercept_sd^2, S), 1 / sd0^2)
  start <- c(stats::qlogis(vapply(seq_len(S), function(k) mean(y[s_id == k]), 0)), m0)
  start[!is.finite(start)] <- 0
  nlp <- function(b) {
    eta <- drop(D %*% b)
    -sum(y * eta - log1p(exp(eta))) + 0.5 * sum(pp * (b - pm)^2)
  }
  grad <- function(b) {
    mu <- stats::plogis(drop(D %*% b))
    -drop(crossprod(D, y - mu)) + pp * (b - pm)
  }
  fit <- stats::optim(start, nlp, grad, method = "BFGS", control = list(maxit = 1000, reltol = 1e-12))
  if (fit$convergence != 0) cli::cli_warn("The posterior mode search did not converge (code {fit$convergence}).")
  b <- fit$par
  mu <- stats::plogis(drop(D %*% b))
  H <- crossprod(D * (mu * (1 - mu)), D) + diag(pp, length(pp))
  V <- solve(H)
  post <- unname(b[-seq_len(S)]); post_sd <- unname(sqrt(diag(V))[-seq_len(S)])
  n_by <- tabulate(s_id, S)
  if (S == 1) {
    cli::cli_warn(c("Updated from one survey ({n_by} people).",
                    "i" = "One panel's quirks would be learned as general: treat these weights as a sensitivity analysis and pool several surveys before using them as defaults."),
                  class = "nr_single_survey")
  }
  unit <- ifelse(per_sd, "per SD", rows$Prior_Unit)
  note <- sprintf(" Updated by nr_update() on %s with %d people from %d survey%s: prior %.4f (SD %.4f) -> posterior %.4f (SD %.4f) %s.",
                  format(Sys.Date()), length(y), S, if (S == 1) "" else "s", m0, sd0, post, post_sd, unit)
  out <- weights
  i <- which(out$Outcome == oc)[match(vars, wt$Predictor)]
  old_eff <- out$Effect[i]
  out$Reference_Weight_Per_SD[i] <- ifelse(per_sd, round(post, 3),
    ifelse(!is.na(old_eff) & old_eff != 0, round(out$Reference_Weight_Per_SD[i] * post / old_eff, 3),
           out$Reference_Weight_Per_SD[i]))
  out$Evidence[i] <- "effect"
  out$Effect[i] <- post
  out$Effect_Unit[i] <- unit
  out$Direction[i] <- as.integer(sign(post))
  out$Standard_Error[i] <- post_sd
  out$Prior_Mean[i] <- post
  out$Prior_SD[i] <- post_sd
  out$Prior_Unit[i] <- unit
  out$Conversion[i] <- paste0(out$Conversion[i], note)
  changes <- tibble::tibble(Predictor = vars, Family = unname(family_names[rows$Family]), Unit = unit,
                            Prior_Mean = m0, Prior_SD = sd0, Posterior_Mean = post, Posterior_SD = post_sd,
                            Shift_In_Prior_SDs = (post - m0) / sd0,
                            Sign_Changed = sign(post) != sign(m0) & m0 != 0)
  intercepts <- tibble::tibble(Survey = seq_len(S), N = n_by,
                               Observed_Rate = vapply(seq_len(S), function(k) mean(y[s_id == k]), 0),
                               Intercept = b[seq_len(S)])
  structure(list(weights = out, changes = changes, intercepts = intercepts, n = length(y),
                 surveys = S, outcome = oc),
            class = "nr_update")
}

#' @export
print.nr_update <- function(x, ...) {
  cat(sprintf("<nr_update> %d people from %d survey%s; outcome %s\n", x$n, x$surveys,
              if (x$surveys == 1) "" else "s", x$outcome))
  if (x$surveys == 1) cat("One survey: a sensitivity analysis, not new defaults.\n")
  ch <- x$changes
  num <- vapply(ch, is.numeric, TRUE)
  ch[num] <- lapply(ch[num], round, 3)
  print(as.data.frame(ch), row.names = FALSE)
  invisible(x)
}
