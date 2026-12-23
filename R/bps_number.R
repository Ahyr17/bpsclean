#' Convert Indonesian Formatted Numbers
#'
#' Converts character vectors using Indonesian
#' thousands and decimal separators into numeric values.
#'
#' @param x A character or numeric vector.
#'
#' @return A numeric vector.
#'
#' @examples
#' bps_number("1.234,56")
#' bps_number(c("2.500", "3.750,50", "100"))
#'
#' @export

bps_number <- function(x) {

  if (is.numeric(x)) {
    return(x)
  }

  x <- trimws(as.character(x))

  x <- gsub(".", "", x, fixed = TRUE)

  x <- gsub(",", ".", x, fixed = TRUE)

  as.numeric(x)
}


