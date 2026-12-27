#' Clean a statistical table conservatively
#'
#' Use \code{decimal = ","} when a source uses Indonesian notation.
#' With automatic detection a value such as \code{"1.234"} can represent
#' two different numbers. Inspect \code{\link{bps_validate}} and repeat
#' the conversion on the original table after checking the source.
#' @param x A data frame, usually returned by read_bps.
#' @param decimal Decimal separator for text numbers, or auto to flag ambiguity.
#' @param numeric_cols Names of columns to parse, or NULL to infer. Automatic
#'   mode skips identifiers and text columns. Specify columns to override.
#' @param region_cols Names of region columns, inferred from names by default.
#' @param markers Strings interpreted as missing in numeric fields only.
#' @return A data frame. Ambiguous or mixed columns retain their original
#'   values. Inspect bps_validate and bps_log before analysis.
#' @examples
#' d <- data.frame(Wilayah = "Kab. Karimun", Nilai = "1.234,50")
#' bps_clean(d)
#' @family cleaning helpers
#' @export
bps_clean <- function(x, decimal = c("auto", ",", "."), numeric_cols = NULL,
                      region_cols = NULL, markers = symbols_bps) {
  clean_table(x, match.arg(decimal), numeric_cols, region_cols, markers, NULL)
}

clean_table <- function(x, decimal, numeric_cols, region_cols, markers, key) {
  if (!is.data.frame(x) || anyDuplicated(names(x))) stop("Need uniquely named columns.")
  meta <- attr(x, "bps", exact = TRUE)
  attr(x, "bps") <- NULL
  if (is.null(meta)) meta <- list(original = x, rows = seq_len(nrow(x)))
  if (!is.null(meta$changes) || !is.null(meta$files) ||
      !identical(x, meta$original)) stop("Clean the original, unmodified table.")
  if (is.null(region_cols)) region_cols <- grep(
    "^(([0-9]+|nama)[ _]+)?(wilayah|kabupaten|provinsi|region|kab[.]?|kota)([^[:alpha:]]|$)",
    names(x),
    value = TRUE, ignore.case = TRUE)
  if (!all(c(region_cols, numeric_cols) %in% names(x))) stop("Unknown columns.")
  changes <- data.frame(row = integer(), column = character(), original = character(),
                        result = character(), action = character())
  for (nm in names(x)) {
    old <- x[[nm]]
    if (!is.character(old) && !is.factor(old)) next
    raw <- as.character(old)
    action <- rep("", length(raw))
    if (nm %in% region_cols && !nm %in% numeric_cols) {
      x[[nm]] <- bps_region(raw)
      action[which(x[[nm]] != raw)] <- "region"
    } else {
      if (!is.null(numeric_cols) && !nm %in% numeric_cols) next
      if (is.null(numeric_cols) &&
          (nm %in% key || grepl("(^|[^a-z])(kode|code|id|no|nomor|nik|nip|zip)([^a-z]|$)", nm,
                 ignore.case = TRUE) || any(grepl("^0[0-9]+$", trimws(raw))))) next
      p <- parse_bps(raw, decimal, markers)
      idx <- meta$numeric_cells[[nm]]$index
      if (length(idx)) {
        p$value[idx] <- meta$numeric_cells[[nm]]$values
        p$status[idx] <- "ok"
      }
      bad <- !p$status %in% c("ok", "missing")
      if (any(bad)) {
        if (is.null(numeric_cols) && all(p$status %in% c("invalid", "missing"))) next
        action[bad] <- p$status[bad]
      } else {
        if (is.null(numeric_cols) && all(p$status == "missing")) {
          action[!is.na(raw)] <- "markers_only"
        } else {
          x[[nm]] <- p$value
          action[!is.na(raw)] <- ifelse(is.na(p$value[!is.na(raw)]), "missing", "number")
        }
      }
    }
    ii <- which(action != "")
    if (length(ii)) changes <- rbind(changes, data.frame(row = meta$rows[ii],
      column = nm, original = raw[ii], result = as.character(x[[nm]][ii]),
      action = action[ii], stringsAsFactors = FALSE))
  }
  meta$changes <- changes
  meta$decimal <- decimal
  attr(x, "bps") <- meta
  x
}

#' Retrieve import metadata and cleaning decisions
#'
#' Inspect the log before sorting or filtering. Row positions refer to the
#' table at the time of processing. Use \code{saveRDS()} to keep the log
#' with the data. The original observations may contain sensitive information.
#' @param x A table returned by a function that records a log.
#' @return The \code{bps} attribute, or \code{NULL} if absent. Fields depend
#'   on the operation. Cleaning records \code{original} and \code{changes},
#'   combined tables record \code{files}, and panels record \code{cells}.
#'   For API responses use \code{attr(x, "audit")} instead.
#' @examples
#' bps_log(bps_clean(data.frame(value = c("1", "-"))))$changes
#' @family cleaning helpers
#' @export
bps_log <- function(x) attr(x, "bps", exact = TRUE)

#' Check a table for problems requiring review
#'
#' @param x A data frame. Validate immediately after cleaning.
#' @param key Optional names defining a unique key. NA and blank text count as missing.
#' @return A data frame of file, row, column and issue. Row is a source
#'   rectangle position for parsing issues, otherwise an output position.
#'   NA row means a column-level issue.
#' @examples
#' bps_validate(bps_clean(data.frame(value = c("1.234", "2"))))
#' @family quality checks
#' @export
bps_validate <- function(x, key = NULL) {
  if (!is.data.frame(x) || !all(key %in% names(x))) stop("Check table and key names.")
  m <- bps_log(x)
  out <- data.frame(file = character(), row = integer(), column = character(),
                    issue = character())
  add <- function(i, nm, issue, file = NA_character_) {
    if (length(i)) out <<- rbind(out, data.frame(file = file, row = i, column = nm,
                                                issue = issue, stringsAsFactors = FALSE))
  }
  logs <- if (is.null(m$files)) list(m) else m$files
  for (log in logs) {
    z <- log$changes
    ii <- which(z$action %in% c("ambiguous", "invalid", "overflow", "precision_loss", "markers_only"))
    add(z$row[ii], z$column[ii], z$action[ii], if (is.null(log$file)) NA_character_ else log$file)
  }
  add(which(duplicated(x)), "", "duplicate_row")
  if (length(key)) {
    add(which(duplicated(x[key])), paste(key, collapse = "+"), "duplicate_key")
    missing_key <- !stats::complete.cases(x[key])
    for (nm in key) {
      v <- x[[nm]]
      if (is.character(v) || is.factor(v)) missing_key <- missing_key | blank(v)
    }
    add(which(missing_key), paste(key, collapse = "+"), "missing_key")
  }
  for (j in seq_along(x)) {
    v <- x[[j]]
    nm <- names(x)[j]
    if (duplicated(names(x))[j]) add(NA_integer_, nm, "duplicate_name")
    if (all(is.na(v))) add(NA_integer_, nm, "empty_column")
    if (is.numeric(v)) add(which(is.infinite(v) | is.nan(v)), nm, "nonfinite")
  }
  out
}

#' Stack Excel files with compatible schemas
#'
#' @param path A folder or vector of file paths.
#' @param sheet Excel sheet name or index.
#' @param decimal Decimal convention passed to bps_clean.
#' @param numeric_cols,region_cols,markers Cleaning settings passed to bps_clean.
#' @param ... Additional arguments to read_bps such as start or range.
#' @return A data frame with a .source column. Mismatched names or data types
#'   cause an error to avoid silent schema changes.
#' @examples
#' bps_combine(system.file("extdata", package = "bpsclean"))
#' @family table imports
#' @export
bps_combine <- function(path, sheet = 1, decimal = "auto", numeric_cols = NULL,
                        region_cols = NULL, markers = symbols_bps, ...) {
  if (length(path) == 1L && dir.exists(path))
    path <- list.files(path, pattern = "\\.xlsx?$", ignore.case = TRUE, full.names = TRUE)
  path <- path[!startsWith(basename(path), "~$")]
  if (!length(path) || anyDuplicated(basename(path))) stop("Need files with distinct names.")
  parts <- lapply(path, function(f) {
    d <- read_bps(f, sheet = sheet, ...)
    bps_clean(d, decimal, numeric_cols, region_cols, markers)
  })
  logs <- lapply(parts, bps_log)
  names(logs) <- basename(path)
  schema <- function(d) vapply(d, typeof, character(1))
  if (".source" %in% names(parts[[1]])) stop("Reserved column .source.")
  for (i in seq_along(parts)) {
    if (!identical(schema(parts[[1]]), schema(parts[[i]])))
      stop("Incompatible schema: ", basename(path[i]))
  }
  for (i in seq_along(parts)) {
    attr(parts[[i]], "bps") <- NULL
    parts[[i]]$.source <- basename(path[i])
  }
  result <- do.call(rbind, parts)
  rownames(result) <- NULL
  attr(result, "bps") <- list(files = logs)
  result
}
