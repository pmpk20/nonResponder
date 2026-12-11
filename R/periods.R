# Periods at risk of break-off for every consented starter in w$persons.
# surveyBurden exposure (blocks routed into and shown) takes precedence over
# the block map; without either there are no periods (NULL).
risk_sets <- function(w) {
  if (!is.null(w$person_period)) return(risk_sets_exposure(w))
  if (!is.null(w$blocks)) return(risk_sets_blocks(w))
  NULL
}

risk_sets_blocks <- function(w) {
  P <- w$persons
  b <- w$blocks
  K <- length(b)
  r <- w$responses[match(P$Response_Id, w$responses$ResponseId), ]
  answered <- function(cols) {
    Reduce(`|`, lapply(cols, function(cl) {
      v <- trimws(as.character(r[[cl]]))
      !is.na(v) & nzchar(v)
    }))
  }
  ans <- matrix(vapply(b, answered, logical(nrow(r))), nrow = nrow(r))
  last <- apply(ans, 1, function(z) if (any(z)) max(which(z)) else 1L)
  exit <- ifelse(P$Status == "complete", K, last)
  idx <- rep(seq_len(nrow(P)), exit)
  per <- sequence(exit)
  ev <- as.integer(P$Status[idx] == "breakoff" & per == exit[idx])
  rho <- NA_real_
  bo <- P$Status == "breakoff"
  if ("Progress" %in% names(r) && sum(bo) >= 10) {
    prog <- suppressWarnings(as.numeric(r$Progress[bo]))
    if (sum(!is.na(prog)) >= 10 && length(unique(prog[!is.na(prog)])) > 1) {
      rho <- if (length(unique(last[bo])) > 1) {
        suppressWarnings(stats::cor(last[bo], prog, method = "spearman", use = "complete.obs"))
      } else 0
      if (!is.na(rho) && rho < 0.3) {
        cli::cli_warn(c("Break-offs' exit blocks hardly follow {.field Progress} (Spearman {round(rho, 2)}).",
                        "i" = "Check that {.arg blocks} lists the blocks in survey order."))
      }
    }
  }
  list(source = "block map", periods = tibble::tibble(Period = seq_len(K), Name = names(b)),
       pp = tibble::tibble(Row = idx, Period = per, Event = ev, Points_Before = NA_real_),
       burden = FALSE, quality = NULL, progress_rho = rho)
}

risk_sets_exposure <- function(w) {
  P <- w$persons
  x <- w$person_period
  x <- x[x$Response_Id %in% P$Response_Id, ]
  none <- setdiff(P$Response_Id, x$Response_Id)
  if (length(none)) {
    cli::cli_abort("{length(none)} starter{?s} ha{?s/ve} no period at risk in the surveyBurden exposure (e.g. {.val {none[1]}}).",
                   class = "nr_breakoff_unusable",
                   reason = sprintf("%d starter(s) have no period at risk in the surveyBurden exposure (e.g. %s)",
                                    length(none), none[1]))
  }
  ords <- sort(unique(x$Flow_Order))
  names_k <- vapply(ords, function(o) x$Block_Name[x$Flow_Order == o][1], "")
  pp <- tibble::tibble(Row = match(x$Response_Id, P$Response_Id), Period = match(x$Flow_Order, ords),
                       Event = 0L, Points_Before = x$Points_Before)
  pp <- pp[order(pp$Row, pp$Period), ]
  last <- !duplicated(pp$Row, fromLast = TRUE)
  pp$Event <- as.integer(last & P$Status[pp$Row] == "breakoff")
  list(source = "surveyBurden", periods = tibble::tibble(Period = seq_along(ords), Name = names_k),
       pp = pp, burden = TRUE, quality = w$exposure_quality, progress_rho = NA_real_)
}

# Pool periods so that each group has at least one event and one non-event.
# `barriers` are periods after which some term switches on (its `after`):
# a group may not span period b and b + 1, or the group's intercept would mix
# rows where the term is off and on, and the term's coefficient would absorb
# the difference in hazard level. When a group cannot be pooled without
# crossing a barrier, that barrier is removed and reported, so the caller can
# drop the terms that enter there.
pool_periods <- function(pp, K, barriers = integer(0)) {
  ev <- tabulate(pp$Period[pp$Event == 1], K)
  n <- tabulate(pp$Period, K)
  g <- seq_len(K)
  g[n == 0] <- NA
  removed <- integer(0)
  last_of <- function(id) max(which(g %in% id))
  repeat {
    ids <- unique(g[!is.na(g)])
    if (length(ids) <= 1) break
    e <- vapply(ids, function(i) sum(ev[g %in% i]), 0)
    s <- vapply(ids, function(i) sum(n[g %in% i]), 0)
    bad <- which(e == 0 | e == s)
    if (!length(bad)) break
    pos <- bad[1]
    can_prev <- pos > 1 && !(last_of(ids[pos - 1]) %in% barriers)
    can_next <- pos < length(ids) && !(last_of(ids[pos]) %in% barriers)
    if (!can_prev && !can_next) {
      b <- if (pos > 1) last_of(ids[pos - 1]) else last_of(ids[pos])
      barriers <- setdiff(barriers, b)
      removed <- c(removed, b)
      next
    }
    into <- if (can_prev) ids[pos - 1] else ids[pos + 1]
    g[g %in% ids[pos]] <- into
  }
  list(group = as.integer(match(g, sort(unique(g[!is.na(g)])))), removed = as.integer(removed))
}
