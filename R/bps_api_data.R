#' Retrieve BPS statistical data
#'
#' Read dynamic statistics from the BPS Web API using the BPS_API_KEY
#' environment variable. No network requests are made on package load.
#' Keep the key private and disable HTTP debugging when using real keys.
#' @details Numeric strings use a dot for the decimal mark. Mixed locale
#'   strings are flagged rather than rescaled. Composite cell codes are
#'   preserved as received, not decoded as regional identifiers.
#' @seealso \url{https://webapi.bps.go.id/documentation/}
#' @param var Variable ID.
#' @param domain Four-digit BPS domain code.
#' @param th BPS period ID, not a calendar year. NULL omits the period
#'   segment. Supply an ID when required by the selected table.
#' @return A data frame with character cell_code and double value.
#'   The audit attribute contains cell_code, value_raw (text after JSON
#'   decoding) and status: ok, marker, missing, ambiguous or invalid.
#'   Only ok cells have numeric values. The metadata attribute contains
#'   the other response fields. Inspect attributes before filtering rows.
#' @examples
#' \dontrun{
#' x <- bps_api_data(var = 145, domain = "0000", th = 100)
#' head(x)
#' table(attr(x, "audit")$status)
#' }
#' @export
bps_api_data <- function(var, domain = "0000", th = NULL) {
  id <- function(x) {
    is.null(dim(x)) && length(x) == 1L && (is.character(x) || is.numeric(x)) &&
      !is.na(x) && grepl("^[0-9]+$", as.character(x))
  }
  if (!id(var) || !id(domain) || nchar(domain) != 4L ||
      (!is.null(th) && !id(th))) {
    stop("Invalid BPS variable, domain or period ID.", call. = FALSE)
  }
  key <- trimws(Sys.getenv("BPS_API_KEY"))
  if (!nzchar(key)) stop("Set BPS_API_KEY first.", call. = FALSE)
  path <- paste0("https://webapi.bps.go.id/v1/api/list/model/data",
                 "/domain/", domain, "/var/", var,
                 if (!is.null(th)) paste0("/th/", th),
                 "/key/", utils::URLencode(key, reserved = TRUE))
  payload <- bps_api_request(path)
  bps_api_cells(payload)
}

bps_api_request <- function(path, perform = httr2::req_perform) {
  resp <- tryCatch({
    req <- httr2::req_timeout(httr2::request(path), 30)
    req <- httr2::req_options(req, followlocation = FALSE)
    req <- httr2::req_error(req, is_error = function(resp) FALSE)
    suppressWarnings(perform(req))
  }, error = function(e) NULL)
  if (is.null(resp)) {
    stop("BPS request failed. Check connection, key and IDs.", call. = FALSE)
  }
  status <- httr2::resp_status(resp)
  if (status != 200L) {
    stop(sprintf("BPS request failed (HTTP %d).", status), call. = FALSE)
  }
  # Decode text directly: never interpret a response as a file name or URL.
  payload <- tryCatch({
    body <- httr2::resp_body_string(resp, encoding = "UTF-8")
    jsonlite::parse_json(body, simplifyVector = FALSE)
  }, error = function(e) NULL)
  if (!is.list(payload) || is.null(names(payload)) || anyDuplicated(names(payload))) {
    stop("Invalid BPS JSON response.", call. = FALSE)
  }
  payload
}

bps_api_cells <- function(payload) {
  if (!is.list(payload) || !identical(payload[["status"]], "OK")) {
    stop("BPS request failed. Check connection, key and IDs.", call. = FALSE)
  }
  cells <- payload[["datacontent"]]
  if (!length(cells)) stop("No BPS data available.", call. = FALSE)
  if (!is.list(cells)) stop("Invalid BPS data object.", call. = FALSE)
  codes <- names(cells)
  if (is.null(codes) || anyNA(codes) || any(!nzchar(trimws(codes)))) {
    stop("Missing BPS cell codes.", call. = FALSE)
  }
  if (anyDuplicated(trimws(codes))) stop("Duplicate BPS cell codes.", call. = FALSE)
  raw <- vapply(cells, function(x) {
    if (is.null(x)) return(NA_character_)
    if (!is.atomic(x) || length(x) != 1L) stop("Invalid BPS value.")
    as.character(x)
  }, character(1), USE.NAMES = FALSE)
  s <- trimws(raw)
  decimal <- "^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$"
  value <- vapply(cells, function(x) {
    if (is.numeric(x)) return(as.double(x))
    if (is.character(x) && grepl(decimal, trimws(x))) {
      return(as.double(trimws(x)))
    }
    NA_real_
  }, numeric(1), USE.NAMES = FALSE)
  value[!is.finite(value)] <- NA_real_
  status <- rep("invalid", length(codes))
  localized <- "^[+-]?[0-9]+([, .][0-9]+)+$"
  status[grepl(localized, s) & !grepl(decimal, s)] <- "ambiguous"
  status[s %in% c("", "...", "-")] <- "marker"
  status[is.na(raw)] <- "missing"
  status[!is.na(value)] <- "ok"
  out <- data.frame(cell_code = codes, value = value, stringsAsFactors = FALSE)
  attr(out, "audit") <- data.frame(cell_code = codes, value_raw = raw,
                                   status = status, stringsAsFactors = FALSE)
  payload$datacontent <- NULL
  attr(out, "metadata") <- payload
  out
}
