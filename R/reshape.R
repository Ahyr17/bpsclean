check_columns <- function(x, cols) {
  if (!is.data.frame(x) || anyDuplicated(names(x)) || anyNA(names(x)) ||
      any(!nzchar(names(x)))) stop("Supply a data frame with unique, nonempty names.")
  if (!is.character(cols) || !length(cols) || anyNA(cols) ||
      anyDuplicated(cols) || !all(cols %in% names(x)))
    stop("Select distinct, existing column names.")
  bad <- cols[!vapply(x[cols], function(v)
    (is.numeric(v) || (is.logical(v) && all(is.na(v)))) && is.null(dim(v)),
    logical(1))]
  if (length(bad)) stop("Check non-numeric columns before continuing: ",
                        paste(bad, collapse = ", "))
}

#' Reshape year-labelled columns into long form
#'
#' @param x Data frame with unique column names, typically after bps_clean.
#' @param cols Names of numeric measures. By default select labels containing
#'   one year from 1800 to 2199. For labels without years, select explicitly.
#' @return A data frame with all unselected columns, .row (input position),
#'   .column (original label), indicator, year and value. A year alone gives
#'   NA for indicator. Explicit labels without a unique year retain their
#'   full text and receive NA for year. Missing values are kept. Review the
#'   input log before reshaping as its coordinates belong to the wide table.
#' @examples
#' x <- data.frame(region = c("Batam", "Bintan"), APS_2024 = c(80, 81),
#'                 APS_2025 = c(82, NA))
#' bps_long(x)
#' @family table transformations
#' @export
bps_long <- function(x, cols = NULL) {
  if (!is.data.frame(x)) stop("Supply a data frame.")
  if (is.null(cols)) {
    years <- bps_year(names(x))
    cols <- names(x)[!is.na(years)]
    if (!length(cols)) stop("No single-year labels found. Specify cols.")
  }
  check_columns(x, cols)
  id <- setdiff(names(x), cols)
  reserved <- c(".row", ".column", "indicator", "year", "value")
  if (any(id %in% reserved)) stop("Rename conflicting identifier columns: ",
                                  paste(intersect(id, reserved), collapse = ", "))
  years <- bps_year(cols)
  labels <- cols
  known <- !is.na(years)
  labels[known] <- sub("(?<![0-9])(18|19|20|21)[0-9]{2}(?![0-9])[*\u00b9\u00b2\u00b3]*",
                       "", cols[known], perl = TRUE)
  labels[known] <- gsub("[[:space:]_.-]+", " ", labels[known])
  labels <- trimws(labels)
  labels[labels == ""] <- NA_character_
  i <- rep(seq_len(nrow(x)), each = length(cols))
  j <- rep(seq_along(cols), times = nrow(x))
  out <- as.data.frame(x[i, id, drop = FALSE], check.names = FALSE)
  attr(out, "bps") <- NULL
  out$.row <- i
  out$.column <- cols[j]
  out$indicator <- labels[j]
  out$year <- years[j]
  values <- lapply(x[cols], as.numeric)
  out$value <- as.numeric(t(do.call(cbind, values)))
  rownames(out) <- NULL
  out
}

#' Compare published totals with the sum of component columns
#'
#' @param x Data frame containing numeric totals and components in the same units.
#' @param total Name of a single total column.
#' @param details Names of mutually exclusive, exhaustive component columns.
#' @param tolerance Absolute allowed difference in the table's units.
#'   Default zero, apart from floating-point precision.
#' @param id Optional identifier column names to include in the result.
#' @return A data frame with input row position, identifiers, observed total,
#'   component sum, signed difference (total minus sum), missing field count
#'   including the total, and status. Status is ok, within_tolerance,
#'   mismatch, incomplete or nonfinite. Missing components are never imputed.
#'   Non-finite values take precedence over incomplete records.
#' @examples
#' x <- data.frame(total = c(100, 100, 100), food = c(60, 60, NA),
#'                 drink = c(40, 39, 20))
#' bps_check_total(x, "total", c("food", "drink"), tolerance = 1)
#' @family quality checks
#' @export
bps_check_total <- function(x, total, details, tolerance = 0, id = character()) {
  if (!is.character(total) || length(total) != 1L ||
      !is.character(details) || !length(details))
    stop("Supply one total and at least one detail column.")
  check_columns(x, c(total, details))
  if (!is.numeric(tolerance) || length(tolerance) != 1L ||
      !is.finite(tolerance) || tolerance < 0) stop("Invalid tolerance.")
  if (!is.character(id) || anyDuplicated(id) || !all(id %in% names(x)) ||
      any(id %in% c(".row", "observed", "detail_sum", "difference", "missing", "status")))
    stop("Invalid or conflicting id columns.")
  observed <- as.numeric(x[[total]])
  parts <- do.call(cbind, lapply(x[details], as.numeric))
  sums <- rowSums(parts)
  diff <- observed - sums
  all_values <- cbind(observed, parts)
  missing <- rowSums(is.na(all_values) & !is.nan(all_values))
  invalid <- rowSums(is.infinite(all_values) | is.nan(all_values)) > 0 |
    is.infinite(sums) | is.infinite(diff)
  eps <- 8 * .Machine$double.eps * pmax(abs(observed), abs(sums))
  status <- rep("mismatch", nrow(x))
  status[which(abs(diff) <= tolerance + eps)] <- "within_tolerance"
  status[which(abs(diff) <= eps)] <- "ok"
  status[missing > 0] <- "incomplete"
  status[invalid] <- "nonfinite"
  diff[invalid | missing > 0] <- NA_real_
  sums[!is.finite(sums)] <- NA_real_
  out <- data.frame(.row = seq_len(nrow(x)))
  for (nm in id) out[[nm]] <- x[[nm]]
  out$observed <- observed
  out$detail_sum <- sums
  out$difference <- diff
  out$missing <- missing
  out$status <- status
  out
}
