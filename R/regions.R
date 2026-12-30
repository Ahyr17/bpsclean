#' Regional reference for BPS and Kemendagri identifiers
#'
#' @param historical Use the 34-province crosswalk between BPS semester 1
#'   of 2021 and Ministry of Home Affairs codes from 2019.
#' @return A data frame of character fields bps, kemendagri, name, type
#'   and province (BPS province code). The default combines 38 verified province pairs
#'   with 472 legacy district pairs outside Papua. No Papua district codes
#'   are supplied in the default reference. This is not a live register.
#' @source BPS SIRUSA variable 225782, Kemendagri BPSDM report 297,
#'   BPS Regulation 5/2021 and Ministry of Home Affairs Regulation 72/2019.
#'   See the installed COPYRIGHTS file for coverage and sources.
#' @examples
#' subset(bps_regions(), province == "21")
#' @family regional references
#' @export
bps_regions <- function(historical = FALSE) {
  if (!is.logical(historical) || length(historical) != 1L || is.na(historical))
    stop("historical must be TRUE or FALSE.")
  read_ref <- function(file) {
    path <- system.file("extdata", file, package = "bpsclean", mustWork = TRUE)
    utils::read.csv(path, colClasses = "character", na.strings = character())
  }
  ref <- read_ref("regions34.csv")
  if (!historical) {
    keep <- ref$type != "province" & !ref$province %in% c("91", "94")
    ref <- rbind(read_ref("provinces38.csv"), ref[keep, , drop = FALSE])
  }
  rownames(ref) <- NULL
  ref
}

check_ref <- function(ref) {
  fields <- c("bps", "kemendagri", "name", "type", "province")
  if (!is.data.frame(ref) || !nrow(ref) || !all(fields %in% names(ref)) ||
      !all(vapply(ref[fields], is.character, logical(1))) || anyNA(ref[fields]))
    stop("Supply non-missing character fields as in bps_regions().")
  if (!all(grepl("^[0-9]{2}([0-9]{2})?$", ref$bps)) ||
      !all(grepl("^[0-9]{2}([.][0-9]{2})?$", ref$kemendagri)) ||
      any(!nzchar(trimws(ref$name))) ||
      !all(ref$type %in% c("province", "kabupaten", "kota")) ||
      !all(substr(ref$bps, 1, 2) == ref$province) ||
      !all((ref$type == "province") == (nchar(ref$bps) == 2L)) ||
      !all((ref$type == "province") == (nchar(ref$kemendagri) == 2L)))
    stop("Invalid reference codes, names or types.")
  invisible(NULL)
}

#' Convert regional codes without guessing ambiguous mappings
#'
#' @param x Province or district codes as text. Integer-like inputs are
#'   accepted. Supply dotted codes as strings to preserve trailing zeros.
#' @param from Input system. The other system is the destination.
#' @param ref Reference in the format returned by bps_regions. Use a
#'   reference matching the observation period. District codes in the
#'   reference must use four digits for BPS and two dotted pairs for Kemendagri.
#' @return A data frame with input, BPS and Kemendagri codes, name, type
#'   and status. Both output codes are NA for invalid, missing, unmatched
#'   or ambiguous inputs. No conversion by prefix substitution is performed.
#' @examples
#' bps_convert_code(c("2101", "2102", "2171"))
#' bps_convert_code(c("21.02", "21.01"), from = "kemendagri")
#' @family regional references
#' @export
bps_convert_code <- function(x, from = c("bps", "kemendagri"), ref = bps_regions()) {
  from <- match.arg(from)
  check_ref(ref)
  if (is.numeric(x) && any(!is.na(x) & (!is.finite(x) | x != trunc(x))))
    stop("Pass dotted codes as text, for example '11.10'.")
  input <- as.character(x)
  key <- trimws(input)
  if (from == "kemendagri") {
    compact <- grepl("^[0-9]{4}$", key)
    key[compact] <- paste0(substr(key[compact], 1, 2), ".", substr(key[compact], 3, 4))
    valid <- grepl("^[0-9]{2}([.][0-9]{2})?$", key)
  } else valid <- grepl("^[0-9]{2}([0-9]{2})?$", key)
  ids <- ref[[from]]
  idx <- match(key, ids)
  status <- rep("matched", length(input))
  status[is.na(idx)] <- "unmatched"
  status[key %in% ids[duplicated(ids)]] <- "ambiguous"
  status[!valid] <- "invalid"
  status[is.na(key) | key == ""] <- "missing"
  idx[status != "matched"] <- NA_integer_
  data.frame(input, bps = ref$bps[idx], kemendagri = ref$kemendagri[idx],
             name = ref$name[idx], type = ref$type[idx], status,
             stringsAsFactors = FALSE)
}

region_key <- function(x) {
  x <- chartr("abcdefghijklmnopqrstuvwxyz", "ABCDEFGHIJKLMNOPQRSTUVWXYZ", trimws(x))
  x <- sub("^KEP[.]? +", "KEPULAUAN ", x)
  gsub("[[:space:].'-]+", "", x)
}

#' Suggest matches for Indonesian province and district names
#'
#' @param x Region names. Prefixes Kab., Kabupaten, Kota and Provinsi
#'   restrict candidate types.
#' @param province Optional BPS province code or full name, scalar or one
#'   per input. NA leaves the search unrestricted for that row.
#' @param level Search districts (kabupaten and kota) or provinces.
#' @param max_distance Maximum edit distance. Zero disables fuzzy suggestions.
#'   Distance is additionally capped at one edit per four input letters.
#' @param ref Reference returned by bps_regions or an equivalent data frame.
#' @details The reference accepts Toba Samosir for Toba (1206) and
#'   Mahakam Hulu for Mahakam Ulu (6411) as legacy search labels.
#' @return A data frame. Only exact normalized matches or unique aliases populate the code
#'   fields. Fuzzy suggestions and ties have NA codes. Review candidates
#'   before using bps_convert_code. Distances use utils::adist.
#' @examples
#' bps_match_region(c("Kab. Karimun", "Batm", "Tanjungpinang"), province = "21")
#' bps_match_region(c("Bogor", "Kota Bogor"))
#' @family regional references
#' @export
bps_match_region <- function(x, province = NULL, level = c("district", "province"),
                             max_distance = 2L, ref = bps_regions()) {
  check_ref(ref)
  level <- match.arg(level)
  if (!is.numeric(max_distance) || length(max_distance) != 1L ||
      !is.finite(max_distance) || max_distance < 0 || max_distance != floor(max_distance))
    stop("Use a non-negative integer max_distance.")
  input <- as.character(x)
  n <- length(input)
  if (is.null(province)) province <- NA_character_
  if (!length(province) %in% c(1L, n)) stop("Supply one province or one per row.")
  p <- trimws(rep_len(as.character(province), n))
  prov <- ref[ref$type == "province", , drop = FALSE]
  named <- !is.na(p) & !grepl("^[0-9]{2}$", p)
  province_names <- sub("^PROV(INSI)?([.] *| +)", "", toupper(p[named]))
  prov_keys <- region_key(prov$name)
  matches <- match(region_key(province_names), prov_keys)
  matches[prov_keys[matches] %in% prov_keys[duplicated(prov_keys)]] <- NA_integer_
  p[named] <- prov$bps[matches]
  invalid_p <- (named & is.na(p)) | (!is.na(p) & !p %in% ref$province)
  pool <- ref[(ref$type == "province") == (level == "province"), , drop = FALSE]
  keys <- region_key(pool$name)
  aliases <- rep(NA_character_, nrow(pool))
  district <- pool$type == "kabupaten"
  aliases[district & pool$bps == "1206" & keys == "TOBA"] <- "TOBASAMOSIR"
  aliases[district & pool$bps == "6411" & keys == "MAHAKAMULU"] <- "MAHAKAMHULU"
  blank <- rep(NA_character_, n)
  out <- data.frame(input, bps = blank, kemendagri = blank, candidates = blank,
                    distance = rep(NA_integer_, n), status = rep("unmatched", n),
                    stringsAsFactors = FALSE)
  for (i in seq_along(input)) {
    s <- toupper(trimws(input[i]))
    if (is.na(s) || !nzchar(s)) {
      out$status[i] <- "missing"
      next
    }
    if (invalid_p[i]) {
      out$status[i] <- "unknown_province"
      next
    }
    use <- is.na(p[i]) | pool$province == p[i]
    prefixes <- c(kabupaten = "^KAB(UPATEN)?([.] *| +)", kota = "^KOTA +",
                  province = "^PROV(INSI)?([.] *| +)")
    for (kind in names(prefixes)) if (grepl(prefixes[kind], s)) {
      use <- use & pool$type == kind
      s <- sub(prefixes[kind], "", s)
      s <- sub("^ADM(INISTRASI)?([.] *| +)", "", s)
      break
    }
    key <- region_key(s)
    if (!nzchar(key) || !any(use)) next
    hits <- which(use & (keys == key | aliases == key))
    best <- 0L
    if (!length(hits)) {
      cap <- min(max_distance, nchar(key) %/% 4L)
      possible <- which(use & abs(nchar(keys) - nchar(key)) <= cap)
      if (!cap || !length(possible)) next
      distances <- as.vector(utils::adist(key, keys[possible]))
      best <- min(distances)
      if (best > cap) next
      hits <- possible[distances == best]
    }
    out$distance[i] <- best
    out$candidates[i] <- paste(paste0(pool$type[hits], " ", pool$name[hits],
                                      " [", pool$bps[hits], "]"), collapse = " | ")
    if (length(hits) > 1L) out$status[i] <- "ambiguous"
    else if (best > 0L) out$status[i] <- "review"
    else {
      out$status[i] <- "exact"
      out$bps[i] <- pool$bps[hits]
      out$kemendagri[i] <- pool$kemendagri[hits]
    }
  }
  out
}
