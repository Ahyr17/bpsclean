# Unit grammar is deliberately closed: unknown qualifiers must not disappear.
unit_spec <- function(label) {
  unknown <- list(unit = NA_character_, scale = NA_real_, basis = NA_character_)
  if (is.na(label)) return(unknown)
  s <- tolower(trimws(label))
  s <- gsub("[[:space:]_]+", " ", s)
  s <- gsub(" *(/| per ) *", "/", s)
  s <- gsub("rp[.]", "rp", s)
  s <- gsub("km\u00b2", "km2", s, fixed = TRUE)
  s <- gsub("km^2", "km2", s, fixed = TRUE)
  s <- gsub("m\u00b2", "m2", s, fixed = TRUE)
  s <- gsub("m^2", "m2", s, fixed = TRUE)
  if (!nzchar(s) || grepl("/$", s)) return(unknown)
  parts <- strsplit(s, "/", fixed = TRUE)[[1L]]
  denom <- parts[-1L]
  bases <- c(kapita = "capita", orang = "capita", jiwa = "capita",
             bulan = "month", tahun = "year", hari = "day", km2 = "km2",
             ha = "ha", "rumah tangga" = "household")
  if (!all(denom %in% names(bases))) return(unknown)
  words <- strsplit(parts[1L], " ", fixed = TRUE)[[1L]]
  scales <- c(ribu = 1e3, juta = 1e6, miliar = 1e9, milyar = 1e9, triliun = 1e12)
  pos <- which(words %in% names(scales))
  if (length(pos) > 1L) return(unknown)
  scale <- if (length(pos)) unname(scales[words[pos]]) else 1
  if (length(pos)) words <- words[-pos]
  aliases <- c(rp = "IDR", rupiah = "IDR", orang = "person", jiwa = "person",
    "rumah tangga" = "household", persen = "percent", "%" = "percent",
    "persentase" = "percent", "poin persentase" = "percentage_point",
    proporsi = "proportion", indeks = "index", tahun = "year", bulan = "month",
    hari = "day", kunjungan = "visit", unit = "unit", ton = "tonne",
    kilogram = "kg", kg = "kg", gram = "g", g = "g", meter = "m", m = "m",
    km = "km", kilometer = "km", hektar = "ha", ha = "ha", m2 = "m2",
    km2 = "km2", liter = "litre", l = "litre")
  unit <- unname(aliases[paste(words, collapse = " ")])
  if (is.na(unit) || (scale != 1 && unit %in%
    c("percent", "percentage_point", "proportion", "index"))) return(unknown)
  list(unit = unit, scale = scale, basis = paste(bases[denom], collapse = "/"))
}

unit_label <- function(s) {
  if (is.na(s) || !is.na(unit_spec(s)$unit)) return(s)
  groups <- regmatches(s, gregexpr("\\([^()]+\\)|\\[[^][]+\\]", s, perl = TRUE))[[1L]]
  if (length(groups) != 1L) return(s)
  inside <- substring(groups, 2L, nchar(groups) - 1L)
  suffix <- trimws(substring(s, regexpr(groups, s, fixed = TRUE)[1L] + nchar(groups)))
  if (grepl("^(/|per[[:space:]])", suffix, ignore.case = TRUE))
    return(paste(inside, suffix))
  if (grepl("[()]", gsub(groups, "", s, fixed = TRUE))) return(s)
  inside
}

#' Compare statistical unit metadata without rescaling observations
#'
#' @param x Character unit labels, headings with one parenthesized or
#'   bracketed unit, or a data frame whose column names are checked.
#' @param expected A single unit for all entries or one per entry in order.
#'   Named units must match all column names and are aligned by name.
#' @return One row per label. Status is ok, scale_mismatch, basis_mismatch,
#'   unit_mismatch, unknown, unknown_expected or missing. Unit takes precedence
#'   over denominator and then scale. Only explicit unit text is compared.
#'   A blank basis means the unit text has no denominator. No observations
#'   are modified. Recognized labels include rupiah, people (jiwa),
#'   percentages (persen), years (tahun) and metric units such as kg.
#'   The words ribu and juta specify scales of a thousand and a million.
#'   A denominator such as per kapita changes the basis.
#' @examples
#' bps_check_units(c("PDRB (Ribu Rp)", "Rp", "Juta Rupiah"), "Rp")
#' bps_check_units(c("jiwa/km2", "orang", "kg"), "jiwa")
#' @family quality checks
#' @export
bps_check_units <- function(x, expected) {
  if (is.data.frame(x)) x <- names(x)
  if (!is.character(x) || !is.character(expected))
    stop("Use text labels or a data frame, and text units for expected.")
  if (!is.null(names(expected))) {
    if (anyDuplicated(names(expected)) || any(!nzchar(names(expected))) ||
        anyNA(names(expected)) || !setequal(names(expected), x))
      stop("Named expected units must cover exactly the input labels.")
    expected <- expected[x]
  }
  if (!length(expected) %in% c(1L, length(x))) stop("Use one expected unit or one per label.")
  expected <- rep_len(unname(expected), length(x))
  read_units <- function(z) {
    specs <- lapply(z, function(s) unit_spec(unit_label(s)))
    list(unit = vapply(specs, "[[", character(1), "unit", USE.NAMES = FALSE),
         scale = vapply(specs, "[[", numeric(1), "scale", USE.NAMES = FALSE),
         basis = vapply(specs, "[[", character(1), "basis", USE.NAMES = FALSE))
  }
  a <- read_units(x)
  b <- read_units(expected)
  status <- rep("ok", length(x))
  status[which(a$scale != b$scale)] <- "scale_mismatch"
  status[which(a$basis != b$basis)] <- "basis_mismatch"
  status[which(a$unit != b$unit)] <- "unit_mismatch"
  status[is.na(a$unit)] <- "unknown"
  status[is.na(b$unit)] <- "unknown_expected"
  status[is.na(x) | !nzchar(trimws(x))] <- "missing"
  data.frame(label = unname(x), expected, unit = a$unit, scale = a$scale,
             basis = a$basis, expected_unit = b$unit, expected_scale = b$scale,
             expected_basis = b$basis, status, stringsAsFactors = FALSE)
}
