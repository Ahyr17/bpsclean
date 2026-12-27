#' Preview numbered lines of a text-based PDF page
#'
#' @param path Local PDF file. Requires the optional pdftools package.
#' @param page One positive page number, starting at 1.
#' @details Checks the first 1024 bytes for a PDF signature before parsing.
#'   Empty files, non-PDF downloads and unreadable documents produce
#'   separate errors. The signature alone does not establish validity.
#' @return A character vector named by line number. Spaces are retained.
#' @examples
#' if (requireNamespace("pdftools", quietly = TRUE)) {
#'   path <- system.file("extdata", "example.pdf", package = "bpsclean")
#'   lines <- bps_pdf_lines(path, page = 2)
#'   cat(sprintf("%3s | %s\n", names(lines), lines), sep = "")
#' }
#' @family table imports
#' @export
bps_pdf_lines <- function(path, page = 1L) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !file.exists(path) || dir.exists(path)) stop("Supply a local PDF file.")
  if (!is.numeric(page) || length(page) != 1L || !is.finite(page) ||
      page < 1 || page != floor(page)) stop("Invalid page number.")
  path <- normalizePath(path, mustWork = TRUE)
  prefix <- tryCatch(suppressWarnings(readBin(path, "raw", n = 1024L)),
    error = function(e) stop("Cannot read the PDF file. Check file permissions.", call. = FALSE))
  if (!length(prefix))
    stop("The PDF file is empty. Download it again.", call. = FALSE)
  if (!length(grepRaw("%PDF-", prefix, fixed = TRUE)))
    stop("Not a PDF file. Select the actual PDF, not an HTML page or spreadsheet.",
         call. = FALSE)
  if (!requireNamespace("pdftools", quietly = TRUE))
    stop("Install pdftools to read PDF files.")
  diagnostics <- FALSE
  pages <- tryCatch(withCallingHandlers(pdftools::pdf_text(path),
    message = function(m) {
      if (startsWith(conditionMessage(m), "PDF error")) {
        diagnostics <<- TRUE
        invokeRestart("muffleMessage")
      }
    }), error = function(e) NULL)
  if (!length(pages))
    stop("Cannot parse PDF. Check for damage, an incomplete download or password protection.",
         call. = FALSE)
  if (page > length(pages)) stop("Page outside the PDF.")
  if (diagnostics)
    warning("PDF parser reported problems. Check extracted text against the original.", call. = FALSE)
  lines <- strsplit(pages[[page]], "\r\n|\n|\r")[[1L]]
  if (!length(lines) || all(blank(lines)))
    stop("No extractable text on the page. Scans need OCR first.")
  names(lines) <- seq_along(lines)
  lines
}

# A column gap must be empty across the selected rows.
pdf_gaps <- function(lines) {
  occupied <- logical(max(nchar(lines)))
  for (s in lines) {
    pos <- which(utf8ToInt(enc2utf8(s)) != 32L)
    occupied[pos] <- TRUE
  }
  runs <- rle(occupied)
  ends <- cumsum(runs$lengths)
  use <- which(!runs$values & runs$lengths >= 2L &
                 ends > runs$lengths & ends < length(occupied))
  ends[use] - runs$lengths[use] %/% 2L
}

pdf_table <- function(lines, path, page, start, end, header, breaks) {
  lines <- unname(lines)
  valid <- function(i) is.numeric(i) && length(i) == 1L &&
    i %in% seq_along(lines)
  if (!valid(start) || !valid(end) || start > end) stop("Invalid body lines.")
  if (!is.numeric(header) || !all(header %in% seq_len(start - 1L)) ||
      is.unsorted(header, strictly = TRUE)) stop("Invalid header lines.")
  rows <- seq.int(start, end)
  rows <- rows[!blank(lines[rows])]
  if (!length(rows)) stop("Empty PDF table.")
  ix <- c(header, rows)
  text <- lines[ix]
  width <- max(nchar(text))
  if (is.null(breaks)) breaks <- pdf_gaps(text)
  if (!is.numeric(breaks) || !length(breaks) ||
      !all(breaks %in% seq_len(width - 1L)) || is.unsorted(breaks, strictly = TRUE))
    stop("No valid column breaks. Supply increasing character positions.")
  for (b in breaks) {
    if (any(nzchar(trimws(substring(text, b, b))) &
            nzchar(trimws(substring(text, b + 1L, b + 1L)))))
      stop("Column break splits a word. Review breaks and line selection.")
  }
  cols <- Map(function(a, b) {
    z <- trimws(substring(text, a, b))
    z[!nzchar(z)] <- NA_character_
    z
  }, c(1L, breaks + 1L), c(breaks, width))
  names(cols) <- paste0("V", seq_along(cols))
  raw <- as.data.frame(cols, stringsAsFactors = FALSE)
  h <- raw[seq_along(header), , drop = FALSE]
  d <- raw[length(header) + seq_along(rows), , drop = FALSE]
  if (anyNA(d[[1L]]) || any(rowSums(!is.na(d[-1L])) == 0L))
    stop("Incomplete row. Check wrapped labels, notes and column breaks.")
  if (length(header)) names(d) <- bps_header(h)
  rownames(d) <- NULL
  attr(d, "bps") <- list(file = basename(path), page = page, rows = rows,
    bounds = c(start = start, end = end), breaks = breaks, header = h,
    header_rows = header, source_lines = lines[ix], original = d)
  d
}

#' Extract one aligned table from a text-based PDF page
#'
#' @inheritParams bps_pdf_lines
#' @param start,end First and last body line from bps_pdf_lines, inclusive.
#' @param header Increasing header line numbers before start. Defaults to
#'   the preceding line. Use integer(0) for generated column names.
#' @param breaks Character positions after which to split each line,
#'   counting from 1 including leading spaces. NULL infers common gaps
#'   of two or more spaces across header and body lines.
#' @details Select one table on one page. Exclude notes and page numbers.
#'   Only single-line records with a nonempty first column are supported.
#'   Review inferred breaks before analysis. Wrapped text, watermarks and
#'   merged cells can cause incorrect alignment. No OCR is performed.
#' @return A character data frame with empty cells as NA. Use bps_log
#'   for line numbers and column breaks, then bps_clean for conversion.
#' @examples
#' if (requireNamespace("pdftools", quietly = TRUE)) {
#'   path <- system.file("extdata", "example.pdf", package = "bpsclean")
#'   x <- read_bps_pdf(path, page = 2, start = 2, end = 3, header = 1)
#'   bps_log(x)$breaks
#'   bps_clean(x)
#' }
#' @family table imports
#' @export
read_bps_pdf <- function(path, page = 1L, start, end, header = NULL, breaks = NULL) {
  if (missing(start) || missing(end)) stop("Select start and end using bps_pdf_lines().")
  if (!is.numeric(start) || length(start) != 1L || !is.finite(start))
    stop("Invalid body lines.")
  lines <- bps_pdf_lines(path, page)
  if (is.null(header)) header <- if (isTRUE(start == 1)) integer() else start - 1L
  pdf_table(lines, path, page, start, end, header, breaks)
}
