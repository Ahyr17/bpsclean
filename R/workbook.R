#' Summarize cleaning decisions by column
#'
#' Run this before filtering, sorting or renaming columns. For a raw table,
#' first call \code{\link{bps_clean}} to create the cleaning log.
#' @param x An unchanged result from bps_clean, bps_auto or bps_combine.
#' @return One row per column. \code{numbers} counts logged conversions,
#'   including numeric cells in mixed Excel columns. \code{markers} counts
#'   symbols replaced with NA. \code{missing} includes pre-existing NA values.
#'   \code{missing_pct} uses all rows as the denominator. \code{review}
#'   counts flagged cells in columns retained for inspection.
#'   Use bps_validate separately to check keys and duplicate rows.
#' @examples
#' d <- bps_clean(data.frame(PDRB = c("38767", "62922", "...")))
#' bps_summary(d)
#' @family cleaning helpers
#' @export
bps_summary <- function(x) {
  m <- bps_log(x)
  if (!is.data.frame(x) || (is.null(m$changes) && is.null(m$files)))
    stop("Use bps_clean() or bps_combine() before bps_summary().")
  logs <- if (is.null(m$files)) list(m) else m$files
  columns <- names(logs[[1]]$original)
  if (!is.null(m$files)) columns <- c(columns, ".source")
  n <- sum(vapply(logs, function(z) nrow(z$original), integer(1)))
  if (!identical(names(x), columns) || nrow(x) != n)
    stop("Summarize the original cleaning output before filtering or renaming.")
  actions <- do.call(rbind, lapply(logs, function(z) z$changes))
  count <- function(types) {
    selected <- actions$column[actions$action %in% types]
    tabulate(match(selected, columns), nbins = length(columns))
  }
  missing <- unname(vapply(x, function(z) sum(is.na(z)), integer(1)))
  data.frame(column = columns, rows = rep(n, length(columns)),
             numbers = count("number"), markers = count("missing"),
             missing = missing,
             missing_pct = if (n) round(100 * missing / n, 2) else
               rep(NA_real_, length(columns)),
             review = count(c("invalid", "overflow", "precision_loss", "ambiguous", "markers_only")),
             stringsAsFactors = FALSE)
}

#' Import Excel sheets as separate tables
#'
#' @param path Path to one xls or xlsx workbook.
#' @param sheets Sheet names or positive positions, in the desired order.
#'   NULL reads all sheets.
#' @param clean Apply bps_clean to each table.
#' @param clean_args Named list of arguments passed to bps_clean.
#' @param on_error Stop at the first failed sheet, or warn and keep the
#'   successful tables with messages in the errors attribute.
#' @param start,end,header,range Shared read_bps settings. Supply a range
#'   without a sheet name. For different layouts use separate calls.
#' @return A named list of tables with individual logs. An error is raised
#'   if no sheet can be imported. Sheets are never stacked automatically.
#' @examples
#' f <- system.file("extdata", "example.xlsx", package = "bpsclean")
#' tabs <- read_bps_sheets(f, clean = TRUE)
#' lapply(tabs, bps_summary)
#' @family table imports
#' @export
read_bps_sheets <- function(path, sheets = NULL, clean = FALSE, clean_args = list(),
                            on_error = c("stop", "warn"), start = NULL, end = NULL,
                            header = NULL, range = NULL) {
  on_error <- match.arg(on_error)
  if (!is.logical(clean) || length(clean) != 1L || is.na(clean))
    stop("clean must be TRUE or FALSE.")
  if (!is.list(clean_args) || (length(clean_args) &&
      (!clean || is.null(names(clean_args)) || anyDuplicated(names(clean_args)) ||
       !all(names(clean_args) %in% setdiff(names(formals(bps_clean)), "x")))))
    stop("Supply named clean_args with clean = TRUE.")
  if (!is.null(range) && (!is.character(range) || length(range) != 1L ||
      is.na(range) || grepl("!", range, fixed = TRUE)))
    stop("Use a range without a sheet name.")
  available <- readxl::excel_sheets(path)
  if (is.null(sheets)) sheets <- available
  if (is.numeric(sheets)) {
    if (!all(sheets %in% seq_along(available))) stop("Invalid sheet index.")
    sheets <- available[sheets]
  }
  if (!is.character(sheets) || !length(sheets) || anyDuplicated(sheets) ||
      !all(sheets %in% available)) stop("Select distinct, existing sheet names.")
  result <- list()
  errors <- character()
  for (s in sheets) {
    d <- tryCatch({
      raw <- read_bps(path, sheet = s, start = start, end = end,
                      header = header, range = range)
      if (clean) do.call(bps_clean, c(list(x = raw), clean_args)) else raw
    }, error = identity)
    if (inherits(d, "error")) {
      msg <- paste0("Sheet '", s, "': ", conditionMessage(d))
      if (on_error == "stop") stop(msg, call. = FALSE)
      errors[s] <- msg
    } else result[[s]] <- d
  }
  if (!length(result)) stop(paste(errors, collapse = "\n"), call. = FALSE)
  if (length(errors)) {
    attr(result, "errors") <- errors
    warning(paste(errors, collapse = "\n"), call. = FALSE)
  }
  result
}
