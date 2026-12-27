#' Identify the effects of the 2022 Papua province splits
#'
#' @param x Province or district codes, in the specified source system.
#' @param from Code system of x. Supply dotted district codes as strings.
#' @param historical TRUE for the 34-province input geography. FALSE
#'   for the 38-province input geography. Never inferred from survey year.
#' @return One row per input. Province fields use BPS codes in both modes.
#'   Parent rows have multiple possible successors and no unique destination.
#'   new_province marks a new province. moved_district marks a historical
#'   district assigned to a new province. retained_district marks one
#'   remaining with its parent. outside_scope makes no historical claim.
#'   Missing or unverified codes are never filled. No new district code or
#'   statistical allocation is inferred. See README for sources.
#' @examples
#' bps_split(c("94", "95", "92", "21"))
#' bps_split(c("9401", "9107", "9171"), historical = TRUE)
#' @family regional references
#' @export
bps_split <- function(x, from = c("bps", "kemendagri"), historical = FALSE) {
  ref <- bps_regions(historical)
  lookup <- bps_convert_code(x, match.arg(from), ref)
  events <- utils::read.csv(system.file("extdata", "splits2022.csv",
    package = "bpsclean", mustWork = TRUE), colClasses = "character")
  members <- strsplit(events$legacy_bps, " ", fixed = TRUE)
  n <- nrow(lookup)
  empty <- rep(NA_character_, n)
  result <- data.frame(input = lookup$input, name = lookup$name,
    source = rep(if (historical) "historical34" else "current38", n),
    old_province = empty, new_province = empty, successors = empty,
    law = empty, status = lookup$status, stringsAsFactors = FALSE)
  for (i in which(lookup$status == "matched")) {
    code <- lookup$bps[i]
    parent <- substr(code, 1L, 2L)
    group <- which(events$old_province == parent)
    child <- match(code, events$new_province)
    if (!is.na(child)) {
      result$status[i] <- "new_province"
      result$old_province[i] <- events$old_province[child]
      result$new_province[i] <- code
      result$law[i] <- events$law[child]
    } else if (!length(group)) {
      result$status[i] <- "outside_scope"
    } else if (nchar(code) == 2L) {
      result$status[i] <- "parent"
      result$old_province[i] <- parent
      result$successors[i] <- paste(c(parent, events$new_province[group]), collapse = "|")
      result$law[i] <- paste(events$law[group], collapse = "|")
    } else if (historical) {
      moved <- which(vapply(members[group], function(z) code %in% z, logical(1)))
      result$old_province[i] <- parent
      if (length(moved) == 1L) {
        result$status[i] <- "moved_district"
        result$new_province[i] <- events$new_province[group[moved]]
        result$law[i] <- events$law[group[moved]]
      } else if (!length(moved)) {
        result$status[i] <- "retained_district"
        result$new_province[i] <- parent
        result$law[i] <- paste(events$law[group], collapse = "|")
      } else result$status[i] <- "ambiguous"
    } else result$status[i] <- "unmatched"
  }
  result
}
