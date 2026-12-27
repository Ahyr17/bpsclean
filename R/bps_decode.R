# Match only observed codes, avoiding a product of every metadata category.
decode_indices <- function(codes, dictionaries) {
  n <- length(codes)
  result <- matrix(NA_integer_, nrow = n, ncol = length(dictionaries))
  counts <- integer(n)
  widths <- lapply(dictionaries, function(d) unique(nchar(d)))
  visit <- function(rows, depth, offset, path) {
    keys <- dictionaries[[depth]]
    for (width in widths[[depth]]) {
      token <- substring(codes[rows], offset + 1L, offset + width)
      pos <- match(token, keys)
      keep <- which(!is.na(pos) & nchar(token) == width)
      if (!length(keep)) next
      ix <- rows[keep]
      matched <- cbind(path[keep, , drop = FALSE], pos[keep])
      if (depth < length(dictionaries)) {
        visit(ix, depth + 1L, offset + width, matched)
      } else {
        complete <- which(nchar(codes[ix]) == offset + width)
        dest <- ix[complete]
        counts[dest] <<- counts[dest] + 1L
        result[dest, ] <<- matched[complete, , drop = FALSE]
      }
    }
  }
  visit(seq_len(n), 1L, 0L, matrix(integer(), nrow = n, ncol = 0L))
  result[counts != 1L, ] <- NA_integer_
  list(index = result, status = ifelse(counts == 1L, "ok",
                                      ifelse(counts == 0L, "unmatched", "ambiguous")))
}

#' Decode the five dimensions of BPS dynamic table cells
#'
#' @param x An unmodified result from bps_api_data.
#' @param strict Stop on ambiguous or unmatched codes. FALSE retains the
#'   original cells with missing dimension fields and a decode_status.
#' @return One row per original cell, in input order. IDs are text.
#'   The vertical dimension can represent regions or other categories.
#'   The five keys are matched in the order vervar, var, turvar, tahun,
#'   turtahun. No absent cells are filled. Both audit and metadata survive.
#' @examples
#' \dontrun{
#' periods <- bps_periods(39, domain = "2100")
#' th <- periods$th_id[periods$period == "2024"]
#' x <- bps_api_data(39, domain = "2100", th = th)
#' head(bps_decode(x))
#' }
#' @family BPS data requests
#' @export
bps_decode <- function(x, strict = TRUE) {
  if (!is.logical(strict) || length(strict) != 1L || is.na(strict))
    stop("strict must be TRUE or FALSE.")
  meta <- attr(x, "metadata", exact = TRUE)
  audit <- attr(x, "audit", exact = TRUE)
  if (!is.data.frame(x) || !nrow(x) || !is.character(x$cell_code) ||
      anyNA(x$cell_code) || anyDuplicated(x$cell_code) || !is.double(x$value) ||
      !is.data.frame(audit) || !identical(audit$cell_code, x$cell_code) ||
      !is.character(audit$status) || !is.list(meta))
    stop("Use the original bps_api_data() output with aligned audit and metadata.")
  fields <- c("vervar", "var", "turvar", "tahun", "turtahun")
  dims <- meta[fields]
  ids <- lapply(dims, function(d) {
    if (!is.list(d) || !length(d)) stop("Missing BPS dimension metadata.")
    keys <- vapply(d, api_field, character(1), key = "val", USE.NAMES = FALSE)
    if (anyNA(keys) || any(!nzchar(trimws(keys))) || anyDuplicated(keys))
      stop("Invalid or duplicate dimension IDs.")
    keys
  })
  decoded <- decode_indices(x$cell_code, ids)
  if (strict && any(decoded$status != "ok"))
    stop("Unmatched or ambiguous BPS cell codes. Inspect bps_decode(x, strict = FALSE).")
  out <- data.frame(cell_code = x$cell_code, stringsAsFactors = FALSE)
  labels <- c("vertical", "variable", "breakdown", "period", "subperiod")
  id_names <- c("vertical_id", "var_id", "breakdown_id", "th_id", "subperiod_id")
  for (i in seq_along(dims)) {
    j <- decoded$index[, i]
    out[[id_names[i]]] <- ids[[i]][j]
    out[[labels[i]]] <- vapply(dims[[i]], api_field, character(1), key = "label",
                               USE.NAMES = FALSE)[j]
  }
  out$unit <- vapply(dims[[2L]], api_field, character(1), key = "unit",
                     USE.NAMES = FALSE)[decoded$index[, 2L]]
  out$value <- x$value
  out$value_status <- audit$status
  out$decode_status <- decoded$status
  attr(out, "audit") <- audit
  attr(out, "metadata") <- meta
  out
}

#' Download a uniquely identified BPS indicator for one calendar year
#'
#' @param keyword Search text. Only a single catalog hit is accepted.
#' @param year Four-digit calendar year matched exactly to the period label.
#' @param var Explicit variable ID instead of keyword.
#' @inheritParams bps_variables
#' @return A decoded table as in bps_decode, with the service domain
#'   in the domain column. No automatic choice among multiple hits.
#' @examples
#' \dontrun{
#' choices <- bps_search("penduduk miskin", domain = "2100")
#' x <- bps_download(var = 39, year = 2024, domain = "2100")
#' unique(x[c("variable", "unit", "subperiod")])
#' }
#' @family BPS data requests
#' @export
bps_download <- function(keyword = NULL, year, domain = "0000", var = NULL,
                         max_pages = 20L) {
  if (is.null(var) == is.null(keyword)) stop("Supply exactly one of keyword or var.")
  if (missing(year) || length(year) != 1L || is.na(year) ||
      !grepl("^[0-9]{4}$", as.character(year)))
    stop("Supply a four-digit calendar year.")
  if (!is.null(keyword)) {
    hits <- bps_search(keyword, domain, max_pages = max_pages)
    if (!nrow(hits)) stop("No BPS indicator matched the keyword.")
    if (nrow(hits) != 1L)
      stop(nrow(hits), " indicators matched. Use bps_search() and select var explicitly.")
    var <- hits$var_id[1L]
  }
  periods <- bps_periods(var, domain, max_pages = max_pages)
  th <- periods$th_id[which(trimws(periods$period) == as.character(year))]
  if (length(th) != 1L)
    stop("No unique period for the requested year. Check bps_periods().")
  download_period(var, domain, th, year)
}

download_period <- function(var, domain, th, year) {
  out <- bps_decode(bps_api_data(var, domain, th))
  if (any(out$var_id != as.character(var)) || any(out$th_id != th) ||
      anyNA(out$period) || any(trimws(out$period) != as.character(year)))
    stop("The BPS response does not match the requested indicator and period.")
  out$domain <- as.character(domain)
  out
}
