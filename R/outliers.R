# Assign group numbers without concatenating raw key strings.
group_index <- function(x, by) {
  if (!is.character(by) || anyNA(by) || anyDuplicated(by) || !all(by %in% names(x)))
    stop("Select distinct existing grouping columns.")
  if (!length(by)) return(rep(1L, nrow(x)))
  parts <- lapply(by, function(nm) {
    v <- x[[nm]]
    if (!is.atomic(v) || !is.null(dim(v)) || any(blank(v)))
      stop("Grouping columns must be complete, nonblank vectors.")
    match(v, unique(v))
  })
  code <- do.call(paste, parts)
  match(code, unique(code))
}

#' Flag statistical outliers and values outside a specified range
#'
#' @param x A nonempty data frame.
#' @param cols Numeric measure names. Exclude identifiers.
#' @param by Optional names of grouping columns, for example year.
#' @param method Use quartile fences (iqr) or median plus or minus a
#'   multiple of the scaled median absolute deviation (mad).
#' @param multiplier Positive fence multiplier. Defaults to 1.5 for iqr
#'   and 3 for mad.
#' @param min_n Minimum finite sample size per group, at least four.
#' @param limits Optional inclusive numeric range applied to every measure.
#'   A range violation takes precedence even in small groups.
#' @return One row per input cell with input row, column, value, finite
#'   sample size, statistical fences, status and flag. Only nonfinite,
#'   outside_range and outlier are flagged. Missing, insufficient and
#'   zero_spread indicate unassessed cells. Values are never changed.
#' @examples
#' d <- data.frame(rate = c(7, 8, 9, 10, 80, NA))
#' subset(bps_outliers(d, "rate", limits = c(0, 100)), flag)
#' @family quality checks
#' @export
bps_outliers <- function(x, cols, by = character(), method = c("iqr", "mad"),
                         multiplier = NULL, min_n = 4L, limits = NULL) {
  check_columns(x, cols)
  if (!nrow(x) || any(cols %in% by)) stop("Use nonempty data and separate grouping columns.")
  method <- match.arg(method)
  if (is.null(multiplier)) multiplier <- if (method == "iqr") 1.5 else 3
  scalar <- function(z) is.numeric(z) && length(z) == 1L && is.finite(z)
  if (!scalar(multiplier) || multiplier <= 0) stop("Expected a positive multiplier.")
  if (!scalar(min_n) || min_n < 4 || min_n != floor(min_n)) stop("Invalid min_n.")
  if (!is.null(limits) && (!is.numeric(limits) || length(limits) != 2L ||
      anyNA(limits) || limits[1] > limits[2])) stop("Invalid limits.")
  groups <- split(seq_len(nrow(x)), group_index(x, by))
  do.call(rbind, lapply(unname(cols), function(nm) {
    v <- as.numeric(x[[nm]])
    status <- rep("ok", length(v))
    lower <- upper <- rep(NA_real_, length(v))
    n <- integer(length(v))
    for (i in groups) {
      z <- v[i][is.finite(v[i])]
      n[i] <- length(z)
      if (length(z) < min_n) {
        status[i] <- "insufficient"
        next
      }
      if (method == "iqr") {
        q <- stats::quantile(z, c(.25, .75), names = FALSE)
        spread <- diff(q)
      } else {
        q <- rep(stats::median(z), 2)
        spread <- stats::mad(z, center = q[1])
      }
      if (spread == 0) {
        status[i] <- "zero_spread"
        next
      }
      lower[i] <- q[1] - multiplier * spread
      upper[i] <- q[2] + multiplier * spread
    }
    status[which(v < lower | v > upper)] <- "outlier"
    if (!is.null(limits)) status[which(v < limits[1] | v > limits[2])] <- "outside_range"
    status[is.na(v)] <- "missing"
    status[is.nan(v) | is.infinite(v)] <- "nonfinite"
    data.frame(row = seq_along(v), column = nm, value = v, n = n, lower = lower,
      upper = upper, status = status,
      flag = status %in% c("outlier", "outside_range", "nonfinite"), stringsAsFactors = FALSE)
  }))
}
