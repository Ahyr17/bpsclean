# Optional, manual integration check. Run from the package root in RStudio.
local({
  if (!nzchar(trimws(Sys.getenv("BPS_API_KEY"))))
    stop("BPS_API_KEY is missing. Set it privately, then restart R.", call. = FALSE)
  if (!file.exists("R/bps_api_data.R"))
    stop("Run from the bpsclean project root.", call. = FALSE)
  devtools::load_all(".", export_all = FALSE, quiet = TRUE)
  stopifnot(nrow(bps_domains("prov")) > 0L, nrow(bps_search("kemiskinan")) > 0L)
  x <- bps_download(var = 70, year = 2023)
  audit <- attr(x, "audit")
  metadata <- attr(x, "metadata")
  stopifnot(
    all(x$decode_status == "ok"), all(x$period == "2023"), nrow(x) > 0L,
    is.character(x$cell_code), !anyDuplicated(x$cell_code),
    is.double(x$value), all(is.na(x$value) | is.finite(x$value)),
    identical(audit$cell_code, x$cell_code),
    identical(audit$status == "ok", !is.na(x$value)),
    identical(metadata$status, "OK"), is.null(metadata$datacontent)
  )
  if (!any(audit$status == "ok"))
    stop("The response contained no usable numeric values.", call. = FALSE)
  message("BPS response structure verified. Rows: ", nrow(x))
  print(table(audit$status))
  if (any(audit$status %in% c("invalid", "ambiguous")))
    warning("Check invalid or ambiguous cells before analysis.")
})

# Exercise multiple years without assuming a fixed number of subperiods.
local({
  batch <- bps_download_many(c(70, 182), 2022:2023)
  d <- batch$data
  a <- attr(d, "audit")
  stopifnot(nrow(batch$report) == 4L, all(batch$report$status == "ok"),
            identical(names(batch$metadata), batch$report$request_id),
            identical(d$request_id, a$request_id),
            identical(d$cell_code, a$cell_code),
            identical(d$value_status, a$status),
            sum(batch$report$rows) == nrow(d))
  print(batch$report)
})
