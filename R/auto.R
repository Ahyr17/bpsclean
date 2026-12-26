#' Import, clean and validate one statistical table
#'
#' @param x A data frame or the path to one local xls, xlsx or PDF file.
#' @param ... Named reader arguments. For Excel use sheet, range, start,
#'   end or header as in read_bps. For a PDF supply start and end, and
#'   optionally page, header and breaks as in read_bps_pdf.
#' @inheritParams bps_clean
#' @param key Optional character vector of unique key column names.
#'   Key columns skip automatic numeric conversion. Explicit numeric_cols
#'   takes precedence. Region name normalization still applies.
#' @param strict If TRUE, stop on any issue reported by bps_validate.
#'   Otherwise warn once and retain the data and issue report.
#' @details Workbooks with multiple sheets require an explicit sheet.
#'   Use read_bps_sheets for bulk import. PDF line numbers come from
#'   bps_pdf_lines. Data frames carrying a BPS API audit retain their
#'   original column types by default. Inspect API value statuses separately.
#'   Validation does not impute, deduplicate or remove observations.
#' @return A cleaned data frame. Inspect bps_log(result)$issues before
#'   editing or filtering. Parsing issues use source positions, while
#'   duplicate and missing key checks use output positions.
#' @seealso \code{\link{bps_summary}}, \code{\link{bps_validate}},
#'   \code{\link{read_bps}}, \code{\link{read_bps_pdf}}
#' @examples
#' f <- system.file("extdata", "example.xlsx", package = "bpsclean")
#' x <- bps_auto(f, key = "Kabupaten/Kota")
#' bps_summary(x)
#' bps_log(x)$issues
#' bps_auto(data.frame(Kode = "01", Nilai = "1.234,50"))
#' @export
bps_auto <- function(x, ..., decimal = c("auto", ",", "."), numeric_cols = NULL,
                     region_cols = NULL, markers = symbols_bps, key = NULL,
                     strict = FALSE) {
  args <- list(...)
  if (!is.logical(strict) || length(strict) != 1L || is.na(strict))
    stop("strict must be TRUE or FALSE.")
  check_names <- function(z) {
    is.null(z) || (is.character(z) && is.null(dim(z)) &&
      !anyNA(z) && all(nzchar(z)) && !anyDuplicated(z))
  }
  if (!all(vapply(list(key, numeric_cols, region_cols), check_names, logical(1))))
    stop("Use distinct column names for key, numeric_cols and region_cols.")
  decimal <- match.arg(decimal)
  if (is.data.frame(x)) {
    if (length(args)) stop("Reader arguments cannot be used with a data frame.")
    raw <- x
  } else {
    if (!is.character(x) || length(x) != 1L || is.na(x) ||
        !nzchar(trimws(x)) || dir.exists(x))
      stop("Supply a data frame or one existing local file.")
    if (!file.exists(x))
      stop("File not found: ", x, ". Supply an existing path or use bps_auto(file.choose()).",
           call. = FALSE)
    ext <- tolower(tools::file_ext(x))
    reader <- switch(ext, xls = , xlsx = read_bps, pdf = read_bps_pdf,
                     stop("Supported formats are xls, xlsx and PDF."))
    if (length(args) && (is.null(names(args)) || anyDuplicated(names(args)) ||
        !all(names(args) %in% setdiff(names(formals(reader)), "path"))))
      stop("Use distinct named reader arguments for this file format.")
    if (ext != "pdf") {
      if (!is.null(args$range) && any(grepl("!", args$range, fixed = TRUE)))
        stop("Specify sheet separately from range.")
      if (is.null(args$sheet) && length(readxl::excel_sheets(x)) > 1L)
        stop("Multiple sheets. Choose sheet or use read_bps_sheets().")
      if (!is.null(args$sheet) && length(args$sheet) != 1L)
        stop("Choose one sheet.")
    }
    raw <- do.call(reader, c(list(path = x), args))
  }
  if (!nrow(raw) || !ncol(raw) || anyNA(names(raw)) || any(!nzchar(names(raw))))
    stop("Supply a nonempty table with named columns.")
  if (!all(key %in% names(raw))) stop("Unknown key column.")
  if (any(vapply(raw, function(v) is.list(v) || !is.null(dim(v)), logical(1))))
    stop("Use a flat table without list or matrix columns.")
  if (!is.null(attr(raw, "audit", exact = TRUE))) {
    if (is.null(numeric_cols)) numeric_cols <- character()
    if (is.null(region_cols)) region_cols <- character()
  }
  out <- clean_table(raw, decimal, numeric_cols, region_cols, markers, key)
  issues <- bps_validate(out, key)
  attr(out, "bps")$issues <- issues
  attr(out, "bps")$key <- key
  if (nrow(issues)) {
    msg <- paste0(nrow(issues), " validation issue(s): ",
                  paste(unique(issues$issue), collapse = ", "), ".")
    if (strict) stop(msg, " Rerun with strict = FALSE to inspect.", call. = FALSE)
    warning(msg, " Inspect bps_log(result)$issues.", call. = FALSE)
  }
  out
}
