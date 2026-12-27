#' Download multiple BPS indicators and calendar years
#'
#' @param vars Distinct numeric or text variable IDs from bps_search.
#' @param years Distinct four-digit years, as numbers or text.
#' @inheritParams bps_variables
#' @param on_error Stop on the first failure, or warn once and return a
#'   report with partial results. HTTP 401, 403 and 429 halt further requests.
#' @details Requires BPS_API_KEY. Requests run sequentially in variable
#'   then year order. The period catalog is fetched once per variable.
#'   A year must match exactly one period label. No combinations are
#'   imputed. Check the units and dimensions before using bps_panel.
#' @return A list with data (decoded rows, or NULL if none succeeded),
#'   report (one row per requested pair) and metadata keyed by request_id.
#'   The audit attribute of data includes request_id, original cell codes,
#'   raw values and parsing statuses. Report status is ok, unavailable,
#'   ambiguous, catalog_error, data_error or skipped. A successful request
#'   can still contain missing values. The non_ok count includes all cells
#'   whose value_status is not ok.
#' @examples
#' \dontrun{
#' batch <- bps_download_many(c(39, 181), 2023:2024, domain = "2100", on_error = "warn")
#' batch$report
#' head(batch$data)
#' }
#' @family BPS data requests
#' @export
bps_download_many <- function(vars, years, domain = "0000", max_pages = 20L,
                              on_error = c("stop", "warn")) {
  on_error <- match.arg(on_error)
  api_ids(domain)
  max_pages <- api_page(max_pages)
  validate <- function(x, pattern, what) {
    if (!length(x) || !is.null(dim(x)) || !(is.character(x) || is.numeric(x)) ||
        anyNA(x) || !all(grepl(pattern, as.character(x))) ||
        anyDuplicated(as.character(x)))
      stop("Supply distinct valid ", what, ".", call. = FALSE)
    unname(as.character(x))
  }
  vars <- validate(vars, "^[0-9]+$", "variable IDs")
  years <- validate(years, "^[1-9][0-9]{3}$", "four-digit years")
  if (!nzchar(trimws(Sys.getenv("BPS_API_KEY"))))
    stop("Set BPS_API_KEY first.", call. = FALSE)
  ids <- rep(vars, each = length(years))
  yrs <- rep(years, times = length(vars))
  report <- data.frame(request_id = paste(ids, yrs, sep = "_"), domain = domain,
    var_id = ids, year = as.integer(yrs), th_id = NA_character_,
    status = "skipped", rows = 0L, non_ok = 0L, message = NA_character_,
    stringsAsFactors = FALSE)
  tables <- audits <- metadata <- vector("list", length(ids))
  names(metadata) <- report$request_id
  for (i in seq_along(ids)) {
    if (i == 1L || ids[i] != ids[i - 1L])
      periods <- tryCatch(bps_periods(ids[i], domain, max_pages = max_pages),
                          error = identity)
    result <- NULL
    if (inherits(periods, "error")) {
      status <- "catalog_error"
      msg <- conditionMessage(periods)
    } else {
      th <- periods$th_id[which(trimws(periods$period) == yrs[i])]
      if (length(th) != 1L) {
        status <- if (length(th)) "ambiguous" else "unavailable"
        msg <- if (length(th)) "Multiple matching periods." else "No matching period."
      } else {
        report$th_id[i] <- th
        result <- tryCatch(download_period(ids[i], domain, th, yrs[i]), error = identity)
        if (inherits(result, "error")) {
          status <- "data_error"
          msg <- conditionMessage(result)
        }
      }
    }
    if (!is.data.frame(result)) {
      if (on_error == "stop")
        stop("BPS request ", report$request_id[i], ": ", msg, call. = FALSE)
      report$status[i] <- status
      report$message[i] <- msg
      if (grepl("HTTP (401|403|429)", msg)) break
      next
    }
    report$status[i] <- "ok"
    report$rows[i] <- nrow(result)
    report$non_ok[i] <- sum(result$value_status != "ok")
    metadata[[i]] <- attr(result, "metadata")
    audit <- attr(result, "audit")
    audit$request_id <- result$request_id <- report$request_id[i]
    attr(result, "metadata") <- attr(result, "audit") <- NULL
    tables[[i]] <- result
    audits[[i]] <- audit
  }
  ok <- report$status == "ok"
  if (any(!ok))
    warning(sum(!ok), " of ", length(ok), " requests failed or skipped. Inspect $report.",
            call. = FALSE)
  data <- NULL
  if (any(ok)) {
    data <- do.call(rbind, tables[ok])
    attr(data, "audit") <- do.call(rbind, audits[ok])
  }
  list(data = data, report = report, metadata = metadata[ok])
}
