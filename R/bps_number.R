symbols_bps <- c("", "-", "...", "..", "NA", "N/A", "\u2013", "\u2014")

#' Replace selected statistical markers with missing values
#'
#' @param x A vector. Factors are converted to text.
#' @param markers Exact strings matched after trimming. Exclude a dash if
#'   its meaning needs to be decided later.
#' @return The vector with matching entries set to NA.
#' @examples
#' bps_missing(c("-", "0", "..."))
#' @family cleaning helpers
#' @export
bps_missing <- function(x, markers = symbols_bps) {
  if (is.factor(x)) x <- as.character(x)
  x[trimws(as.character(x)) %in% markers] <- NA
  x
}

strip_mark <- function(x) {
  trimws(sub("[[:space:]]*(\\(\\*+\\)|\\*+|\\([0-9]+\\)|[[:space:]]+[0-9]+/|[\u00b9\u00b2\u00b3]+)$",
             "", trimws(x)))
}

parse_bps <- function(x, decimal, markers) {
  if (is.numeric(x)) return(list(value = x, status = rep("ok", length(x))))
  raw <- trimws(as.character(x))
  z <- strip_mark(bps_missing(raw, markers))
  # Only a nonempty marker can be recognized after removing a footnote.
  z[z %in% setdiff(markers, c("", NA_character_))] <- NA_character_
  z <- gsub("[\u00a0\u202f]", " ", z)
  space <- grepl("^[+-]?[0-9]{1,3}( [0-9]{3})+([.,][0-9]+)?$", z)
  z[space] <- gsub(" ", "", z[space], fixed = TRUE)
  id <- grepl("^[+-]?([0-9]+|[1-9][0-9]{0,2}(\\.[0-9]{3})+)(,[0-9]+)?$", z)
  en <- grepl("^[+-]?([0-9]+|[1-9][0-9]{0,2}(,[0-9]{3})+)(\\.[0-9]+)?$", z)
  ambiguous <- id & en & grepl("[.,]", z)
  if (decimal == "auto") {
    id[ambiguous] <- en[ambiguous] <- FALSE
  } else if (decimal == ",") en[] <- FALSE else id[] <- FALSE
  out <- rep(NA_real_, length(z))
  out[id] <- as.numeric(chartr(",", ".", gsub(".", "", z[id], fixed = TRUE)))
  out[en] <- as.numeric(gsub(",", "", z[en], fixed = TRUE))
  status <- rep("invalid", length(z))
  status[is.na(z)] <- "missing"
  status[id | en] <- "ok"
  if (decimal == "auto") status[ambiguous] <- "ambiguous"
  status[is.infinite(out)] <- "overflow"
  out[is.infinite(out)] <- NA_real_
  # Check the original digits before accepting large values rounded by R.
  large <- which(abs(out) >= 2^53)
  if (length(large)) {
    literal <- ifelse(id[large],
      chartr(",", ".", gsub(".", "", z[large], fixed = TRUE)),
      gsub(",", "", z[large], fixed = TRUE))
    digits <- sub("[.]0+$", "", sub("^[+-]?0*", "", literal))
    loss <- large[digits != sprintf("%.0f", abs(out[large]))]
    status[loss] <- "precision_loss"
    out[loss] <- NA_real_
  }
  list(value = out, status = status)
}

#' Parse numbers with explicit or inferred decimal separators
#'
#' @param x Numeric or character vector.
#' @param decimal Decimal separator. Comma means Indonesian notation.
#'   Auto mode rejects ambiguous strings such as 1.234.
#' @param markers Text treated as missing.
#' @param strict Stop instead of warning on unrecognized numbers.
#' @return A numeric vector. Rejected values become NA with a warning
#'   unless strict is TRUE. Numeric input is left unchanged.
#'   Text at or above 2^53 in magnitude must round-trip as an exact
#'   whole number. Keep long identifiers as text.
#' @examples
#' bps_number(c("1.234,56", "2.500", "-"))
#' bps_number("0.329", decimal = ".")
#' @family cleaning helpers
#' @export
bps_number <- function(x, decimal = c(",", ".", "auto"),
                       markers = symbols_bps, strict = FALSE) {
  parsed <- parse_bps(x, match.arg(decimal), markers)
  bad <- which(!parsed$status %in% c("ok", "missing"))
  if (length(bad)) {
    msg <- paste("Invalid or ambiguous number at position", paste(bad, collapse = ", "))
    if (any(parsed$status == "precision_loss"))
      msg <- paste(msg, "(risk of precision loss, keep large identifiers as text)")
    if (strict) stop(msg, call. = FALSE) else warning(msg, call. = FALSE)
  }
  parsed$value
}

#' Normalize Indonesian region prefixes without guessing region types
#'
#' @param x Region labels.
#' @return Character vector with standardized prefixes and spaces.
#' @examples
#' bps_region(c("Kab. Karimun", "KOTA  BATAM", "Bintan"))
#' @family cleaning helpers
#' @export
bps_region <- function(x) {
  x <- trimws(gsub("[[:space:]\u00a0]+", " ", as.character(x)))
  x <- sub("^(kab(upaten)?\\.? |kab\\.)(?=\\S)", "Kabupaten ", x,
           ignore.case = TRUE, perl = TRUE)
  x <- sub("^kota ", "Kota ", x, ignore.case = TRUE)
  sub("^prov(insi)?\\.? ", "Provinsi ", x, ignore.case = TRUE)
}

#' Extract one year from a label
#'
#' @param x Labels containing years between 1800 and 2199.
#' @return Integer years, or NA for missing, absent or multiple years.
#' @examples
#' bps_year(c("Maret 2025**", "2020-2025"))
#' @family table structure helpers
#' @export
bps_year <- function(x) {
  x <- as.character(x)
  m <- gregexpr("(?<![0-9])(18|19|20|21)[0-9]{2}(?![0-9])", x, perl = TRUE)
  unname(vapply(regmatches(x, m), function(y)
    if (length(y) == 1L) as.integer(y) else NA_integer_, integer(1)))
}
