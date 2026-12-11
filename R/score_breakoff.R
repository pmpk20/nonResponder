#' Break-off transfer score (score A)
#'
#' Experimental. Fits a discrete-time logit hazard of break-off over the
#' periods at risk of all consented starters, then gives each completer to be
#' scored a probability of breaking off over the expected path. It assumes
#' that what predicts leaving this wave also predicts not returning for the
#' next. That may fail: the two have different mechanisms, completers are the
#' survivors of the trait being modelled, and panel effects may not carry over
#' or may reverse.
#'
#' **Periods.** With [nr_add_burden()]: the QSF blocks each respondent was
#' routed into and shown, and burden so far (points shown in earlier blocks,
#' per 60 points) enters the model. Otherwise the ordered block map given to
#' [nr_map()]: a break-off's exit is the block of their last answered column,
#' checked against `Progress`. Without either, the score is not computed and
#' the reason is recorded. Export column order is never used as survey order.
#' A starter with no surveyBurden period, or a mapped position that is not a
#' period, also gives the fallback (with a warning) rather than an error.
#'
#' **Leakage rule.** Entry predictors enter every period. A predictor measured
#' in a block enters only the periods after it. Completion-only predictors,
#' and predictors with no position, never enter.
#'
#' **Complexity control.** Periods with no events (or no survivors) are pooled
#' with the previous period. Indicator columns (binary predictors, category
#' levels, missing indicators) with fewer than `min_level_events` events at
#' either value (1 or 0, among those at risk) are pooled with the reference. While events per parameter are below
#' `min_events_per_parameter`, terms are dropped: block-measured predictors
#' (demographics) first, then entry paradata, last mapped first; `panel` is
#' kept. Non-convergence or separation (a person coefficient above 10 in
#' absolute value, or fitted probabilities of 0 or 1) gives a fallback with
#' the reason.
#'
#' **Person score.** `P_i = 1 - prod_k (1 - h_ik)^w_k`, where `w_k` is the
#' share of the completers to be scored who were at risk in period `k`, and
#' burden so far is set to those completers' median. The ranking therefore
#' depends on person terms only.
#'
#' @param w An `nr_wave` after [nr_map()].
#' @param min_events_per_parameter Events per parameter below which terms are
#'   dropped.
#' @param min_level_events Events below which an indicator column is pooled
#'   with the reference; also the fewest break-offs needed to fit at all.
#' @return An `nr_score_breakoff` object with `status` `"ok"` or
#'   `"fallback"` (and `reason`).
#' @examples
#' f <- system.file("extdata", "nr_example_panel.csv", package = "nonResponder")
#' w <- nr_status(nr_read_qualtrics(f, id = "ID"), consent = "Consent")
#' w <- nr_map(w, age = "Age", device = "Device", panel = "Panel",
#'   mobile = nr_col("Device", codes = c(mobile = 1, desktop = 0),
#'                   unmatched = "missing", scores = "prior"),
#'   blocks = list(B1 = c("B1_Q1", "B1_Q2"), B2 = c("Age", "Gender", "Education"),
#'                 B3 = c("B3_Q1", "B3_Q2"), B4 = c("B4_Q1", "B4_Q2"),
#'                 B5 = c("B5_Q1", "Further", "Comment")))
#' s <- nr_score_breakoff(w)
#' s$coefficients
#' @export
nr_score_breakoff <- function(w, min_events_per_parameter = 10, min_level_events = 10) {
  check_wave(w, c("status", "persons"))
  unusable <- function(e, rs = NULL) {
    cli::cli_warn(c("The break-off score is not computed: {e$reason}.",
                    "i" = "Output will use the prior score only."))
    breakoff_fallback(e$reason, rs)
  }
  rs <- tryCatch(risk_sets(w), nr_breakoff_unusable = function(e) e)
  if (inherits(rs, "nr_breakoff_unusable")) return(unusable(rs))
  if (is.null(rs)) {
    return(breakoff_fallback(paste("no block map (blocks = in nr_map()) and no surveyBurden",
                                   "exposure (nr_add_burden()), so the periods at risk are unknown")))
  }
  P <- w$persons
  pp <- rs$pp
  n_ev <- sum(pp$Event)
  if (n_ev < min_level_events) {
    return(breakoff_fallback(sprintf("only %d break-off(s): too few to fit a hazard", n_ev), rs))
  }
  quality <- check_quality(P, rs)
  K <- nrow(rs$periods)
  ht <- tryCatch(hazard_terms(w, rs), nr_breakoff_unusable = function(e) e)
  if (inherits(ht, "nr_breakoff_unusable")) return(unusable(ht, rs))
  enters <- vapply(ht$terms, function(t) t$after, 0L)
  pg <- pool_periods(pp, K, barriers = unique(enters[enters > 0]))
  grp <- pg$group
  ng <- max(grp, na.rm = TRUE)
  if (length(pg$removed)) {
    gone <- names(ht$terms)[enters %in% pg$removed]
    ht$terms <- ht$terms[setdiff(names(ht$terms), gone)]
    ht$skipped <- rbind(ht$skipped, tibble::tibble(
      Term = gone,
      Reason = "dropped: no break-offs next to its entry period, so period pooling would cross its entry point"))
  }
  des <- breakoff_design(w, rs, min_level_events, ht)
  dropped <- rbind(ht$skipped, des$pooled)
  burden <- isTRUE(rs$burden)
  cols <- colnames(des$rows)
  n_par <- function(cols) ng + burden + length(cols)
  grp_of <- vapply(ht$terms, function(t) t$group, "")
  order_drop <- c(rev(names(ht$terms)[grp_of == "block"]), rev(names(ht$terms)[grp_of == "entry"]))
  for (t in order_drop) {
    if (n_ev / n_par(cols) >= min_events_per_parameter) break
    gone <- cols[des$term[cols] == t]
    if (!length(gone)) next
    cols <- setdiff(cols, gone)
    dropped <- rbind(dropped, tibble::tibble(
      Term = t, Reason = sprintf("dropped: events per parameter below %g", min_events_per_parameter)))
  }
  if (!length(cols)) return(breakoff_fallback("no person-level terms left to rank completers", rs))

  G <- outer(grp[pp$Period], seq_len(ng), "==") * 1
  colnames(G) <- paste("Period group", seq_len(ng))
  X <- G
  if (burden) X <- cbind(X, "Burden so far (per 60 points)" = pp$Points_Before / 60)
  X <- cbind(X, des$rows[, cols, drop = FALSE])
  df <- as.data.frame(X)
  names(df) <- paste0("x", seq_len(ncol(X)))
  df$y <- pp$Event
  fit <- tryCatch(suppressWarnings(stats::glm(y ~ 0 + ., data = df, family = stats::binomial(),
                                              control = stats::glm.control(maxit = 100))),
                  error = function(e) e)
  if (inherits(fit, "error")) {
    return(breakoff_fallback(paste("the hazard model failed:", conditionMessage(fit)), rs))
  }
  if (!isTRUE(fit$converged)) return(breakoff_fallback("the hazard model did not converge", rs))
  b <- stats::coef(fit)
  names(b) <- colnames(X)
  aliased <- is.na(b)
  b[aliased] <- 0
  sm <- summary(fit)$coefficients
  se <- stats::setNames(rep(NA_real_, ncol(X)), colnames(X))
  se[colnames(X)[match(rownames(sm), names(df))]] <- sm[, 2]
  person <- colnames(X) %in% cols
  fv <- fit$fitted.values
  big <- colnames(X)[person & abs(b) > 10]
  if (length(big) || any(fv < 1e-8 | fv > 1 - 1e-8)) {
    return(breakoff_fallback(paste0("separation in the hazard model",
                                    if (length(big)) paste0(" (", paste(big, collapse = ", "), ")") else ""), rs))
  }

  sc <- which(P$Score)
  at <- pp[P$Score[pp$Row], ]
  wk <- tabulate(at$Period, K) / length(sc)
  lag_ref <- if (burden) vapply(seq_len(K), function(k) {
    v <- at$Points_Before[at$Period == k]
    if (length(v)) stats::median(v) else 0
  }, 0) / 60 else rep(0, K)
  alpha <- rep(NA_real_, K)
  alpha[!is.na(grp)] <- b[grp[!is.na(grp)]]
  b_lag <- if (burden) b[[ng + 1]] else 0
  bp <- b[cols]
  after <- des$after[cols]
  Xs <- des$person[sc, cols, drop = FALSE]
  s <- numeric(length(sc))
  for (k in which(wk > 0 & !is.na(alpha))) {
    lp <- alpha[k] + b_lag * lag_ref[k] + drop(Xs %*% (bp * (k > after)))
    s <- s + wk[k] * stats::plogis(lp, lower.tail = FALSE, log.p = TRUE)
  }
  prob <- 1 - exp(s)
  if (all(prob == 0)) return(breakoff_fallback("no completer was at risk in a modelled period", rs))
  eta <- stats::qlogis(pmin(pmax(prob, 1e-12), 1 - 1e-12))
  structure(list(
    kind = "breakoff", status = "ok", reason = NA_character_, eta = eta, probability = prob,
    ids = P[sc, c("Response_Id", "Participant_Id")],
    coefficients = tibble::tibble(Term = colnames(X), Estimate = unname(b), Std_Error = unname(se),
                                  Enters_After_Period = c(rep(NA_real_, ng + burden), unname(after)),
                                  Aliased = unname(aliased)),
    periods = tibble::tibble(Period = seq_len(K), Name = rs$periods$Name, Group = grp,
                             At_Risk = tabulate(pp$Period, K),
                             Events = tabulate(pp$Period[pp$Event == 1], K),
                             Weight = wk, Burden_Before_Reference = lag_ref * 60),
    dropped = dropped,
    diagnostics = list(source = rs$source, starters = nrow(P), events = n_ev,
                       parameters = ncol(X), events_per_parameter = n_ev / ncol(X),
                       progress_rho = rs$progress_rho, quality = quality)),
    class = c("nr_score_breakoff", "nr_score"))
}

breakoff_fallback <- function(reason, rs = NULL) {
  structure(list(kind = "breakoff", status = "fallback", reason = reason, eta = NULL,
                 diagnostics = list(source = if (is.null(rs)) "none" else rs$source)),
            class = c("nr_score_breakoff", "nr_score"))
}

check_quality <- function(P, rs) {
  q <- rs$quality
  if (is.null(q)) return(NULL)
  bo <- P$Response_Id[P$Status == "breakoff"]
  share <- if (length(bo)) mean(bo %in% q$affected) else 0
  serious <- if (is.null(q$serious)) q$affected else q$serious
  share_serious <- if (length(bo)) mean(bo %in% serious) else 0
  if (share_serious > 0.05) {
    cli::cli_warn("{round(100 * share_serious, 1)}% of break-offs have unresolved loops or routing conflicts (more than 5%): the break-off score is computed anyway; counts are in the About tab.")
  } else if (share > 0.05) {
    cli::cli_inform(c("{round(100 * share, 1)}% of break-offs passed a branch the export cannot settle (for example a quota check or a field set by JavaScript).",
                      "i" = "It is settled by whether they answered later, which is reliable for branches that end the survey; counts are in the About tab."))
  }
  c(q[c("n_unresolved_loops", "n_unresolved_branches", "n_routing_conflicts")],
    list(share_breakoffs_affected = share))
}

# Which mapped predictors enter the hazard, and from which period (leakage rule).
hazard_terms <- function(w, rs) {
  m <- w$map[grepl("breakoff", w$map$Scores, fixed = TRUE), ]
  K <- nrow(rs$periods)
  terms <- list()
  skipped <- tibble::tibble(Term = character(0), Reason = character(0))
  skip <- function(nm, why) tibble::tibble(Term = nm, Reason = why)
  for (i in seq_len(nrow(m))) {
    nm <- m$Predictor[i]
    pos <- trimws(m$Position[i])
    if (is.na(pos)) {
      cli::cli_inform("{.val {nm}} has no position: treated as completion-only, so not in the break-off score.")
      skipped <- rbind(skipped, skip(nm, "no position given: treated as completion-only"))
      next
    }
    if (pos == "completion_only") {
      skipped <- rbind(skipped, skip(nm, "measured at completion: never enters (leakage rule)"))
      next
    }
    after <- if (pos == "entry") 0L else match(pos, trimws(rs$periods$Name))
    if (is.na(after)) {
      cli::cli_abort(c("Position {.val {pos}} of {.val {nm}} is not a period.",
                       "i" = "Use {.val entry}, {.val completion_only} or one of {.val {rs$periods$Name}}."),
                     class = "nr_breakoff_unusable",
                     reason = sprintf("position '%s' of '%s' is not a period (use entry, completion_only or one of %s)",
                                      pos, nm, paste(rs$periods$Name, collapse = ", ")))
    }
    if (after >= K) {
      skipped <- rbind(skipped, skip(nm, "measured in the last period: never enters"))
      next
    }
    terms[[nm]] <- list(name = nm, type = m$Type[i], winsorise = m$Winsorise[i],
                        levels = w$levels[[nm]], after = as.integer(after),
                        group = if (nm == "panel") "panel" else if (after == 0) "entry" else "block")
  }
  list(terms = terms, skipped = skipped)
}

# Person-level and row-level design. Statistics (winsor limits, means,
# levels) use only persons at risk after the term's period, so answers given
# by those who left earlier never touch it.
breakoff_design <- function(w, rs, min_level_events = 10, ht = hazard_terms(w, rs)) {
  P <- w$persons
  pp <- rs$pp
  lastp <- rep(0L, nrow(P))
  mx <- tapply(pp$Period, pp$Row, max)
  lastp[as.integer(names(mx))] <- as.integer(mx)
  person <- list(); rows <- list(); after <- c(); term <- c()
  pooled <- tibble::tibble(Term = character(0), Reason = character(0))
  for (t in ht$terms) {
    active <- lastp > t$after
    tc <- term_columns(P[[t$name]], t, active)
    if (is.null(tc)) {
      pooled <- rbind(pooled, tibble::tibble(Term = t$name, Reason = "no variation among those at risk"))
      next
    }
    on <- pp$Period > t$after
    for (j in colnames(tc$X)) {
      xr <- tc$X[pp$Row, j] * on
      xo <- xr[on]
      if (!length(xo) || all(xo == xo[1])) {
        pooled <- rbind(pooled, tibble::tibble(Term = j, Reason = "no variation among those at risk"))
        next
      }
      ev1 <- sum(xr[pp$Event == 1])
      ev0 <- sum(on & pp$Event == 1) - ev1
      if (tc$indicator[[j]] && min(ev1, ev0) < min_level_events) {
        pooled <- rbind(pooled, tibble::tibble(Term = j, Reason = sprintf(
          "fewer than %d events: pooled with the reference", min_level_events)))
        next
      }
      person[[j]] <- tc$X[, j]
      rows[[j]] <- xr
      after[[j]] <- t$after
      term[[j]] <- t$name
    }
  }
  mk <- function(l, n) if (length(l)) do.call(cbind, l) else matrix(numeric(0), n, 0)
  list(person = mk(person, nrow(P)), rows = mk(rows, nrow(pp)),
       after = unlist(after), term = unlist(term), pooled = pooled)
}

term_columns <- function(v, t, active) {
  if (t$type == "categorical") {
    v <- ifelse(is.na(v), "(missing)", as.character(v))
    lev <- unique(c(t$levels, "(missing)"))
    lev <- lev[lev %in% v[active]]
    if (length(lev) < 2) return(NULL)
    X <- vapply(lev[-1], function(l) as.numeric(v == l), numeric(length(v)))
    X <- matrix(X, nrow = length(v), dimnames = list(NULL, paste0(t$name, ": ", lev[-1])))
    return(list(X = X, indicator = stats::setNames(rep(TRUE, ncol(X)), colnames(X))))
  }
  v <- as.numeric(v)
  obs <- active & !is.na(v)
  if (!any(obs)) return(NULL)
  if (isTRUE(t$winsorise)) {
    lim <- stats::quantile(v[obs], c(0.01, 0.99), names = FALSE)
    v <- pmin(pmax(v, lim[1]), lim[2])
  }
  miss <- is.na(v)
  v[miss] <- mean(v[obs])
  X <- matrix(v, ncol = 1, dimnames = list(NULL, t$name))
  ind <- stats::setNames(t$type == "binary", t$name)
  if (any(miss & active)) {
    X <- cbind(X, matrix(as.numeric(miss), ncol = 1, dimnames = list(NULL, paste0(t$name, ": missing"))))
    ind <- c(ind, stats::setNames(TRUE, paste0(t$name, ": missing")))
  }
  list(X = X, indicator = ind)
}
