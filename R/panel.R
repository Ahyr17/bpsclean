#' Combine indicators and years into a panel
#'
#' @param x A long data frame (for example from bps_long), or a list of
#'   such frames. An unnamed list stacks periods using the indicator column.
#'   A fully named list assigns one indicator name to each input table.
#'   Each named table must also have at most one distinct API var_id if present.
#' @param id One or more column names identifying a region or other strata.
#'   All dimensions that distinguish observations must be included.
#' @param year Name of the four-digit calendar year column.
#' @param indicator Name of the indicator label column. Optional in named
#'   lists, where each table may contain at most one distinct label.
#' @param value Name of the numeric measure column.
#' @param strict If TRUE, reject missing indicator cells and explicit NA values.
#' @details Matches identifiers exactly as text, preserving leading zeros.
#'   Use consistent codes and geographic boundaries across years. The function
#'   does not harmonize regions or convert units. If present, nonblank unit
#'   labels in a column named unit must agree exactly within each indicator.
#'   Duplicate observations always stop the operation. Extra columns are
#'   ignored. Filter or include breakdowns in id before combining API data.
#' @return A data frame with text identifiers, integer years and one double
#'   column per indicator. Rows and indicators follow first appearance.
#'   Only observed identifier-year pairs are included. In bps_log(result),
#'   cells maps panel rows and indicators to one-based input table and row
#'   positions. Status is observed, missing (explicit NA) or absent (no row).
#'   Units are reported as supplied, with NA for unknown units.
#' @examples
#' d <- data.frame(region = c("01", "02"), APS_2024 = c(81, 80),
#'                 APS_2025 = c(82, 83), RLS_2024 = c(9, 10))
#' p <- bps_panel(bps_long(d))
#' bps_log(p)$cells
#' a <- data.frame(region = "01", year = 2024, value = 81)
#' b <- data.frame(region = "01", year = 2024, value = 9)
#' bps_panel(list(APS = a, RLS = b))
#' @family table transformations
#' @export
bps_panel <- function(x, id = "region", year = "year", indicator = "indicator",
                      value = "value", strict = FALSE) {
  if (is.data.frame(x)) x <- list(x)
  if (!is.list(x) || !length(x) || !all(vapply(x, is.data.frame, logical(1))))
    stop("Supply a long data frame or a list of data frames.")
  named <- !is.null(names(x))
  if (named && (any(blank(names(x))) || anyDuplicated(names(x))))
    stop("Use distinct indicator names or a completely unnamed list.")
  if (!is.logical(strict) || length(strict) != 1L || is.na(strict))
    stop("strict must be TRUE or FALSE.")
  valid <- function(z) is.character(z) && is.null(dim(z)) && !any(blank(z))
  if (!valid(id) || !length(id) ||
      !all(vapply(list(year, indicator, value), function(z) valid(z) &&
                  length(z) == 1L, logical(1))) ||
      anyDuplicated(c(id, year, indicator, value, "unit")))
    stop("Select distinct column names. The name unit is reserved.")
  keys <- c(id, year)
  as_key <- function(v) {
    if (!is.null(dim(v)) || !(is.character(v) || is.factor(v) ||
        (is.numeric(v) && !is.object(v) && all(is.finite(v) & abs(v) < 2^53 &
                                               v == trunc(v)))))
      stop("Use text or safe whole numbers for identifiers and years.")
    if (is.numeric(v)) return(sprintf("%.0f", v + 0))
    as.character(v)
  }
  parts <- lapply(seq_along(x), function(i) {
    d <- x[[i]]
    check_columns(d, value)
    if (is.object(d[[value]]) && !is.factor(d[[value]]))
      stop("Supply plain numeric measures.")
    if (!nrow(d) || !all(keys %in% names(d)))
      stop("Missing key columns or empty input table ", i, ".")
    k <- lapply(keys, function(nm) as_key(d[[nm]]))
    names(k) <- keys
    if (any(vapply(k, function(z) any(blank(z)), logical(1))))
      stop("Missing identifier or year in table ", i, ".")
    if (!all(grepl("^[1-9][0-9]{3}$", k[[year]]))) stop("Expected four-digit years.")
    k[[year]] <- as.integer(k[[year]])
    labels <- if (indicator %in% names(d)) as_key(d[[indicator]]) else NULL
    if (named) {
      if (length(unique(labels)) > 1L ||
          ("var_id" %in% names(d) && length(unique(d[["var_id"]])) > 1L))
        stop("Named table ", i, " contains multiple indicators.")
      labels <- rep(names(x)[i], nrow(d))
    }
    if (is.null(labels) || any(blank(labels)) || any(labels %in% keys))
      stop("Supply nonempty indicator names distinct from key columns.")
    v <- as.numeric(d[[value]])
    if (any(is.infinite(v) | is.nan(v))) stop("Nonfinite measure in table ", i, ".")
    u <- rep(NA_character_, nrow(d))
    if ("unit" %in% names(d)) {
      if (!is.null(dim(d$unit)) || is.list(d$unit)) stop("Expected unit labels.")
      u <- as.character(d$unit)
      u[blank(u)] <- NA_character_
    }
    list(key = as.data.frame(k, check.names = FALSE, stringsAsFactors = FALSE),
         label = labels, measure = v, unit = u, source = rep(i, nrow(d)),
         row = seq_len(nrow(d)))
  })
  collect <- function(nm) unlist(lapply(parts, "[[", nm), use.names = FALSE)
  k <- do.call(rbind, lapply(parts, "[[", "key"))
  labels <- collect("label")
  measures <- unique(labels)
  units <- collect("unit")
  unit_map <- vapply(measures, function(m) {
    u <- unique(units[labels == m & !is.na(units)])
    if (length(u) > 1L) stop("Conflicting units for ", m, ".")
    u[1L]
  }, character(1))
  # Encode components separately so punctuation in identifiers is harmless.
  code <- do.call(paste, unname(lapply(k, function(z) match(z, unique(z)))))
  out <- k[!duplicated(code), , drop = FALSE]
  rownames(out) <- NULL
  n <- nrow(out)
  col <- match(labels, measures)
  pos <- match(code, unique(code)) + (col - 1) * n
  dup <- anyDuplicated(pos)
  if (dup) stop("Duplicate observation for ", labels[dup], " in table ",
                collect("source")[dup], ", row ", collect("row")[dup],
                ". Check id and breakdowns.")
  index <- match(seq_len(n * length(measures)), pos)
  vals <- collect("measure")[index]
  status <- ifelse(is.na(index), "absent", ifelse(is.na(vals), "missing", "observed"))
  if (strict && any(status != "observed"))
    stop("Incomplete panel: ", sum(status == "absent"), " absent, ",
         sum(status == "missing"), " missing.")
  for (j in seq_along(measures))
    out[[measures[j]]] <- vals[seq_len(n) + (j - 1) * n]
  cells <- data.frame(panel_row = rep(seq_len(n), length(measures)),
                      indicator = rep(measures, each = n),
                      input = collect("source")[index], input_row = collect("row")[index],
                      status = status, stringsAsFactors = FALSE)
  attr(out, "bps") <- list(key = keys, units = unit_map, cells = cells)
  out
}
