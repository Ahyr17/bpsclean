grid <- function(x) {
  if (!is.matrix(x) && !is.data.frame(x)) stop("Supply a matrix or data frame.")
  if (!nrow(x) || ncol(x) < 2L) stop("Need rows and at least two columns.")
  as.data.frame(x, stringsAsFactors = FALSE, check.names = FALSE)
}

blank <- function(x) is.na(x) | trimws(as.character(x)) == ""

note_rows <- function(x) {
  label <- apply(x, 1L, function(z) z[!blank(z)][1L])
  grepl("^(metadata( indikator)?|sumber( data)?|source|catatan( kaki)?|notes?|keterangan)(\\s*:|\\s*$)",
        trimws(label), ignore.case = TRUE, perl = TRUE)
}

#' Separate explicitly labelled footer rows
#'
#' @param x A raw matrix or data frame containing one table.
#' @return A list of data and notes, split at the first source or note label.
#' @examples
#' bps_footnote(data.frame(a = c("Aceh", "Sumber: BPS"), b = c(2, NA)))
#' @family table structure helpers
#' @export
bps_footnote <- function(x) {
  x <- grid(x)
  cut <- min(c(which(note_rows(x)), nrow(x) + 1L))
  keep <- seq_len(nrow(x)) < cut
  list(data = x[keep, , drop = FALSE], notes = x[!keep, , drop = FALSE])
}

#' Detect the body of a single statistical table
#'
#' @param x Raw rectangular data including headers.
#' @param start,end First and last data row in the imported rectangle.
#'   Override the heuristic for unusual layouts.
#' @return Named integer vector with start and end positions.
#' @examples
#' bps_detect(rbind(c("Region", "2024"), c("Aceh", "15")))
#' @family table structure helpers
#' @export
bps_detect <- function(x, start = NULL, end = NULL) {
  x <- grid(x)
  if (is.null(end)) end <- nrow(bps_footnote(x)$data)
  valid <- function(i) is.numeric(i) && length(i) == 1L && is.finite(i) &&
    i >= 1 && i <= nrow(x) && i == floor(i)
  if (!valid(end)) stop("Invalid end row.")
  if (is.null(start)) {
    a <- x[seq_len(end), , drop = FALSE]
    ok <- apply(a, 1L, function(r) {
      r <- trimws(r)
      v <- r[-1L]
      v <- v[!blank(v)]
      if (blank(r[1L]) || !length(v)) return(FALSE)
      if (all(grepl("^\\([0-9]+\\)$", r[!blank(r)]))) return(FALSE)
      # Match header labels, not place names such as "Kabupaten Karimun".
      label <- tolower(gsub("[[:space:]]+", " ", r[1L]))
      if (all(!is.na(bps_year(v))) &&
          (grepl("^(tahun|kelompok|indikator|bulan)([ /(-]|$)", label) ||
           grepl(paste0("^(nama )?(wilayah|daerah|region|provinsi|province|kabupaten|kab[.]?|kota|",
                        "pulau|kecamatan|desa)( *[/(-].*| administrasi)?$"),
                 label))) return(FALSE)
      first <- parse_bps(r[1L], "auto", symbols_bps)
      if (first$status %in% c("ok", "ambiguous") &&
          is.na(bps_year(r[1L]))) return(TRUE)
      p <- parse_bps(v, "auto", symbols_bps)
      any(p$status %in% c("ok", "ambiguous", "missing", "precision_loss", "overflow"))
    })
    start <- which(ok)[1L]
  }
  if (!valid(start) || start > end) stop("Cannot locate body. Specify start and end.")
  c(start = as.integer(start), end = as.integer(end))
}

#' Flatten stacked headers into unique names
#'
#' @param x Header cells only, as a matrix or data frame.
#' @param sep Separator between levels.
#' @param fill Extend group labels rightward above the last level.
#' @return Unique character names. Blank columns receive positional names.
#' @examples
#' bps_header(rbind(c("Region", "Population", NA), c(NA, "2024", "2025")))
#' @family table structure helpers
#' @export
bps_header <- function(x, sep = "_", fill = TRUE) {
  x <- grid(x)
  h <- as.matrix(x)
  h[is.na(h)] <- ""
  h[] <- trimws(gsub("[[:space:]]+", " ", h))
  if (fill) for (i in seq_len(nrow(h) - 1L)) {
    for (j in seq_len(ncol(h))[-c(1L, 2L)]) {
      if (h[i, j] == "") h[i, j] <- h[i, j - 1L]
    }
  }
  nm <- apply(h, 2L, function(z) paste(unique(z[z != ""]), collapse = sep))
  empty <- which(nm == "")
  if (length(empty)) nm[empty] <- paste0("column_", empty)
  make.unique(unname(nm), sep = "_")
}

#' Read one Excel table and retain its original header and notes
#'
#' @param path Path to an xls or xlsx file.
#' @param sheet Sheet name or index.
#' @param start,end Optional body boundaries relative to the read rectangle.
#' @param header Strictly increasing header row indices or integer(0) for generated names.
#' @param range Optional Excel range passed to readxl.
#' @return A data frame with metadata accessible through bps_log.
#'   Excel numbers in homogeneous numeric columns retain numeric type.
#' @examples
#' f <- system.file("extdata", "example.xlsx", package = "bpsclean")
#' read_bps(f)
#' @family table imports
#' @export
read_bps <- function(path, sheet = 1, start = NULL, end = NULL,
                     header = NULL, range = NULL) {
  cells <- readxl::read_excel(path, sheet = sheet, range = range,
                              col_names = FALSE, col_types = "list",
                              .name_repair = "minimal")
  names(cells) <- paste0("V", seq_along(cells))
  render <- function(z) if (!length(z) || is.na(z)) NA_character_ else as.character(z)
  raw <- as.data.frame(lapply(cells, function(z) vapply(z, render, character(1))))
  bounds <- bps_detect(raw, start, end)
  rows <- seq.int(bounds[1L], bounds[2L])
  if (is.null(header)) {
    header <- seq_len(bounds[1L] - 1L)
    header <- header[vapply(header, function(i) {
      r <- unlist(raw[i, ], use.names = FALSE)
      r <- r[!blank(r)]
      length(r) > 0L && !all(grepl("^\\([0-9]+\\)$", r))
    }, logical(1))]
  }
  if (!is.numeric(header) || anyNA(header) || is.unsorted(header, strictly = TRUE) ||
      !all(header %in% seq_len(bounds[1L] - 1L))) stop("Invalid header rows.")
  d <- raw[rows, , drop = FALSE]
  d <- d[rowSums(!is.na(d)) > 0L, , drop = FALSE]
  rows <- as.integer(rownames(d))
  if (!length(rows)) stop("Empty body.")
  numeric_cells <- list()
  for (j in seq_along(d)) {
    col <- cells[[j]][rows]
    idx <- which(vapply(col, function(z) is.numeric(z) && !is.na(z), logical(1)))
    numeric_cells[[j]] <- list(index = idx, values = as.numeric(unlist(col[idx])))
    if (length(idx) && length(idx) == sum(!is.na(d[[j]]))) {
      d[[j]] <- rep(NA_real_, length(rows))
      d[[j]][idx] <- unlist(col[idx])
    }
  }
  occupied <- vapply(d, function(z) any(!blank(z)), logical(1))
  if (length(header)) occupied <- occupied | vapply(raw[header, , drop = FALSE],
    function(z) any(!blank(z)), logical(1))
  d <- d[, occupied, drop = FALSE]
  numeric_cells <- numeric_cells[occupied]
  if (length(header)) names(d) <- bps_header(raw[header, occupied, drop = FALSE])
  names(numeric_cells) <- names(d)
  attr(d, "bps") <- list(file = basename(path), sheet = sheet, bounds = bounds,
    rows = rows, header = raw[seq_len(bounds[1L] - 1L), , drop = FALSE],
    notes = raw[seq_len(nrow(raw)) > bounds[2L], , drop = FALSE],
    numeric_cells = numeric_cells, original = d)
  d
}
