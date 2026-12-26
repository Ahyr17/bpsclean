# Optional, manual integration check. Run from the package root in RStudio.
# Uses the example IDs published in the BPS Web API guide.
local({
  if (!nzchar(trimws(Sys.getenv("BPS_API_KEY"))))
    stop("BPS_API_KEY is missing. Set it privately, then restart R.", call. = FALSE)
  if (!file.exists("R/bps_api_data.R"))
    stop("Run from the bpsclean project root.", call. = FALSE)
  devtools::load_all(".", export_all = FALSE, quiet = TRUE)
  x <- bps_api_data(var = 145, domain = "0000", th = 100)
  audit <- attr(x, "audit")
  metadata <- attr(x, "metadata")
  stopifnot(
    identical(names(x), c("cell_code", "value")), nrow(x) > 0L,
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
