# Create portable names only where needed. Keep a reversible mapping.
export_names <- function(nm) {
  reserved <- c("all", "and", "by", "eq", "ge", "gt", "le", "lt", "ne", "not",
                "or", "to", "with", "if", "in", "using", "byte", "int", "long",
                "float", "double", "strl", "str", "tostring")
  base <- gsub("[^A-Za-z0-9_]+", "_", nm)
  prefix <- !grepl("^[A-Za-z]", base) | tolower(base) %in% reserved |
    grepl("^str[0-9]+$", tolower(base))
  base[prefix] <- paste0("v_", base[prefix])
  out <- character(length(nm))
  used <- new.env(hash = TRUE, parent = emptyenv())
  for (i in seq_along(base)) {
    s <- substr(base[i], 1L, 32L)
    k <- 1L
    while (exists(tolower(s), used, inherits = FALSE)) {
      k <- k + 1L
      suffix <- paste0("_", k)
      s <- paste0(substr(base[i], 1L, 32L - nchar(suffix)), suffix)
    }
    assign(tolower(s), TRUE, envir = used)
    out[i] <- s
  }
  out
}

#' Export one table to Excel, SPSS or Stata with read-back checks
#'
#' @param x A nonempty data frame of plain numeric, character, factor or
#'   logical columns. Use text for identifiers. Factors become labels and
#'   logical values become 0/1. Convert dates and labelled vectors explicitly.
#' @param path A new .xlsx, .sav or .dta file. The extension selects the writer.
#' @details Excel requires writexl. SPSS and Stata require haven. Numeric
#'   values must be finite or NA. SPSS and Stata use portable variable names
#'   (up to 32 ASCII characters). Missing text becomes an empty string in
#'   these formats. Empty strings become missing in Excel. These conversions
#'   trigger warnings. Only data columns are exported, not row names or logs.
#'   Before copying to the destination the file is read back and checked
#'   for dimensions, column names, missingness, text and numeric values
#'   (exact for whole numbers, relative tolerance 1e-12 otherwise).
#'   Existing paths are never overwritten.
#' @return Invisibly, a data frame of original and exported names with a
#'   path attribute. Keep it to interpret renamed variables.
#' @examples
#' if (requireNamespace("writexl", quietly = TRUE)) {
#'   f <- tempfile(fileext = ".xlsx")
#'   bps_export(data.frame(code = "01", value = 15.5), f)
#'   unlink(f)
#' }
#' @family table transformations
#' @export
bps_export <- function(x, path) {
  path <- output_path(path, c("xlsx", "sav", "dta"))
  fmt <- tolower(tools::file_ext(path))
  excel <- fmt == "xlsx"
  if (!is.data.frame(x) || !nrow(x) || !ncol(x) || any(blank(names(x))) ||
      anyDuplicated(names(x))) stop("Supply a nonempty table with unique column names.")
  if (excel && (nrow(x) > 1048575L || ncol(x) > 16384L))
    stop("Table exceeds the size of a single Excel sheet.")
  if (excel && !requireNamespace("writexl", quietly = TRUE))
    stop("Install writexl for Excel export.")
  if (!excel && !requireNamespace("haven", quietly = TRUE))
    stop("Install haven for SPSS or Stata export.")
  nm <- if (excel) names(x) else export_names(names(x))
  mapping <- data.frame(original = names(x), exported = nm, stringsAsFactors = FALSE)
  attr(mapping, "path") <- path
  data <- lapply(x, function(v) {
    if (!is.null(dim(v)) || (is.object(v) && !is.factor(v)))
      stop("Convert classed or matrix columns explicitly.")
    if (is.factor(v)) v <- as.character(v)
    if (is.character(v)) return(enc2utf8(v))
    if (!is.logical(v) && !is.numeric(v)) stop("Unsupported column type.")
    if (any(is.infinite(v) | is.nan(v))) stop("Replace nonfinite values before export.")
    as.numeric(v)
  })
  text <- vapply(data, is.character, logical(1))
  changed <- FALSE
  for (i in which(text)) {
    v <- data[[i]]
    if (excel && any(nchar(v) > 32767L, na.rm = TRUE)) stop("Excel text too long.")
    if (excel && any(v == "", na.rm = TRUE)) {
      changed <- TRUE
      v[!is.na(v) & v == ""] <- NA_character_
    } else if (!excel && anyNA(v)) {
      changed <- TRUE
      v[is.na(v)] <- ""
    }
    data[[i]] <- v
  }
  if (changed) warning(if (excel) "Excel converts empty strings to NA." else
    "Missing text is exported as an empty string.", call. = FALSE)
  names(data) <- nm
  data <- structure(data, class = "data.frame", row.names = seq_len(nrow(x)))
  tmp <- tempfile(fileext = paste0(".", fmt))
  on.exit(unlink(tmp))
  if (excel) {
    writexl::write_xlsx(data, tmp)
    back <- readxl::read_xlsx(tmp, col_types = ifelse(text, "text", "numeric"),
                              trim_ws = FALSE, .name_repair = "minimal")
  } else if (fmt == "sav") {
    haven::write_sav(data, tmp)
    back <- haven::read_sav(tmp, .name_repair = "minimal")
  } else {
    haven::write_dta(data, tmp, version = 14)
    back <- haven::read_dta(tmp, .name_repair = "minimal")
  }
  if (!identical(dim(data), dim(back)) || !identical(names(back), nm))
    stop("Read-back failed. Check column names and fully blank final rows.")
  for (i in seq_along(data)) {
    a <- data[[i]]
    b <- back[[i]]
    same <- if (text[i]) identical(unname(a), as.character(b)) else
      export_numbers_match(a, b)
    if (!same) stop("Read-back mismatch in column ", i, ". No file exported.")
  }
  if (!file.copy(tmp, path, overwrite = FALSE)) stop("Could not create output file.")
  invisible(mapping)
}

export_numbers_match <- function(a, b) {
  if (!identical(is.na(a), is.na(b))) return(FALSE)
  keep <- !is.na(a)
  if (!any(keep)) return(TRUE)
  if (!is.numeric(b) || any(!is.finite(b[keep]))) return(FALSE)
  a <- a[keep]
  b <- b[keep]
  all(a == b | (a != trunc(a) & abs(a - b) <= 1e-12 * pmax(abs(a), abs(b))))
}
