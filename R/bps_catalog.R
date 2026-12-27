api_ids <- function(domain, var, th = NULL) {
  id <- function(x) {
    is.null(dim(x)) && length(x) == 1L && (is.character(x) || is.numeric(x)) &&
      !is.na(x) && grepl("^[0-9]+$", as.character(x))
  }
  if (!id(domain) || nchar(domain) != 4L || (!missing(var) && !id(var)) ||
      (!is.null(th) && !id(th)))
    stop("Invalid BPS variable, domain or period ID.", call. = FALSE)
}

api_url <- function(route) {
  key <- trimws(Sys.getenv("BPS_API_KEY"))
  if (!nzchar(key)) stop("Set BPS_API_KEY first.", call. = FALSE)
  paste0("https://webapi.bps.go.id/v1/api/", route, "/key/",
         utils::URLencode(key, reserved = TRUE))
}

api_field <- function(x, key) {
  if (!is.list(x)) stop("Malformed BPS record.")
  v <- x[[key]]
  if (is.null(v)) return(NA_character_)
  if (!is.atomic(v) || length(v) != 1L) stop("Malformed BPS field: ", key)
  as.character(v)
}

api_page <- function(x) {
  if (length(x) != 1L || !is.numeric(x) || !is.finite(x) || x < 1 ||
      x > .Machine$integer.max || floor(x) != x) stop("Invalid page number.")
  as.integer(x)
}

api_catalog <- function(route, fields, page = 1L, keyword = NULL, max_pages = 20L) {
  all_pages <- is.null(page)
  index <- if (all_pages) 1L else api_page(page)
  limit <- api_page(max_pages)
  query <- ""
  if (!is.null(keyword)) {
    if (!is.character(keyword) || length(keyword) != 1L || is.na(keyword) ||
        !nzchar(trimws(keyword))) stop("Supply one nonempty keyword.")
    query <- paste0("&keyword=", utils::URLencode(enc2utf8(trimws(keyword)),
                                                  reserved = TRUE, repeated = TRUE))
  }
  url <- api_url(route)
  parts <- list()
  pages <- 0L
  repeat {
    payload <- bps_api_request(paste0(url, "?page=", index, query))
    if (!identical(payload[["status"]], "OK")) stop("BPS catalog request failed.")
    d <- payload[["data"]]
    if (identical(payload[["data-availability"]], "list-not-available")) {
      if (length(parts)) stop("BPS catalog ended before the last page.")
      break
    }
    if (!is.list(d) || length(d) < 2L || !is.list(d[[1L]]) || !is.list(d[[2L]]))
      stop("Malformed BPS catalog response.")
    info <- d[[1L]]
    actual <- api_page(as.numeric(api_field(info, "page")))
    pages_now <- api_page(as.numeric(api_field(info, "pages")))
    if (actual != index || pages_now < index || (pages && pages != pages_now))
      stop("Unexpected BPS pagination. Retry with a narrower search.")
    pages <- pages_now
    if (all_pages && pages > limit)
      stop("Catalog exceeds max_pages. Narrow the keyword or request one page.")
    records <- d[[2L]]
    if (!length(records)) stop("Empty BPS catalog page.")
    cols <- lapply(fields, function(field)
      vapply(records, api_field, character(1), key = field, USE.NAMES = FALSE))
    parts[[length(parts) + 1L]] <- as.data.frame(cols, stringsAsFactors = FALSE)
    if (!all_pages || index == pages) break
    index <- index + 1L
  }
  if (length(parts)) {
    out <- do.call(rbind, parts)
    ids <- out[[1L]]
    if (anyNA(ids) || any(!grepl("^[0-9]+$", ids)) || anyDuplicated(ids))
      stop("Invalid or duplicate BPS catalog IDs.")
  } else {
    out <- as.data.frame(lapply(fields, function(z) character()), stringsAsFactors = FALSE)
  }
  rownames(out) <- NULL
  attr(out, "pages") <- pages
  out
}

#' List service domains available through the BPS Web API
#'
#' @param type One of all, prov (province services), or kab (district services).
#' @return Data frame with domain_id, domain_name and domain_url. Service
#'   domains are distinct from the geographical reference in bps_regions.
#' @details Requires BPS_API_KEY. See the BPS Web API documentation at
#'   \url{https://webapi.bps.go.id/documentation/}.
#' @examples
#' \dontrun{bps_domains("prov")}
#' @family BPS catalog queries
#' @export
bps_domains <- function(type = c("all", "prov", "kab")) {
  d <- api_catalog(paste0("domain/type/", match.arg(type)),
    c(domain_id = "domain_id", domain_name = "domain_name", domain_url = "domain_url"),
    page = NULL)
  if (any(nchar(d$domain_id) != 4L)) stop("Invalid BPS domain ID.")
  d
}

variable_fields <- c(var_id = "var_id", title = "title", subject = "sub_name",
                     unit = "unit", vertical = "vertical")

#' Browse the dynamic variable catalog
#'
#' @param domain Four-digit BPS service domain, as text. Variable IDs are
#'   specific to a domain. Set BPS_API_KEY before making a request.
#' @param page Positive page number, or NULL to fetch all pages.
#' @param max_pages Safety limit for all-page requests. Exceeding this
#'   limit stops without returning partial results.
#' @return Data frame of character IDs, titles, subjects, units and vertical
#'   dimension IDs. The pages attribute gives the server page count.
#' @examples
#' \dontrun{bps_variables("0000", page = 1)}
#' @family BPS catalog queries
#' @export
bps_variables <- function(domain = "0000", page = 1L, max_pages = 20L) {
  api_ids(domain)
  api_catalog(paste0("list/model/var/domain/", domain), variable_fields,
              page = page, max_pages = max_pages)
}

#' Search dynamic BPS indicators by keyword
#'
#' @param keyword Nonempty search text passed to the BPS catalog.
#' @inheritParams bps_variables
#' @return The same columns as bps_variables. Empty searches return zero rows.
#' @examples
#' \dontrun{bps_search("kemiskinan")}
#' @family BPS catalog queries
#' @export
bps_search <- function(keyword, domain = "0000", page = NULL, max_pages = 20L) {
  api_ids(domain)
  if (is.null(keyword)) stop("Supply one nonempty keyword.")
  api_catalog(paste0("list/model/var/domain/", domain), variable_fields,
              page = page, keyword = keyword, max_pages = max_pages)
}

#' List periods for a BPS variable
#'
#' @param var Variable ID from bps_variables or bps_search.
#' @inheritParams bps_variables
#' @return A data frame with th_id, period, var_id and title as text.
#'   Use th_id for bps_api_data and period for calendar-year selection.
#' @examples
#' \dontrun{bps_periods(39, domain = "2100")}
#' @family BPS catalog queries
#' @export
bps_periods <- function(var, domain = "0000", page = NULL, max_pages = 20L) {
  api_ids(domain, var)
  d <- api_catalog(paste0("list/model/th/domain/", domain, "/var/", var),
    c(th_id = "th_id", period = "th", var_id = "var_id", title = "var_name"),
    page = page, max_pages = max_pages)
  if (anyNA(d$var_id) || any(d$var_id != as.character(var)))
    stop("BPS returned periods for another variable.")
  d
}
