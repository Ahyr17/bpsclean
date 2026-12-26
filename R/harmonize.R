#' Harmonize province observations to the historical 34-province geography
#'
#' @param x A nonempty data frame. Select one measure with consistent units.
#' @param code Name of the province code column.
#' @param value Name of the numeric measure column.
#' @param geography Explicit input geography, "current38" or "historical34".
#'   Supply one value for the table or one per row. Not inferred from year.
#' @param method Choose "sum" for additive measures or "weighted_mean" for
#'   rates with comparable denominators. Never sum percentages or indices.
#' @param by Grouping column names such as year, sex or indicator.
#' @param weight Name of the numeric denominator column for weighted_mean.
#'   Weights must be positive and finite.
#' @param from Code system of the input. Output always uses BPS codes.
#' @details Only the 2022 Papua splits in bps_split are handled. Each
#'   represented historical province needs its complete set of components
#'   exactly once per group. Other provinces can be omitted. There is no
#'   allocation from old boundaries to new ones. Missing measures propagate.
#' @return A data frame with grouping columns, historical BPS code, historical
#'   province name, value and number of components. bps_log(result)$mapping
#'   links input rows to output rows and records the source geography.
#' @seealso \code{\link{bps_split}}, \code{\link{bps_regions}}
#' @examples
#' d <- data.frame(kode = c("91", "92"), total = c(10, 20))
#' bps_harmonize(d, "kode", "total", "current38", "sum")
#' @export
bps_harmonize <- function(x, code, value, geography, method, by = character(),
                          weight = NULL, from = c("bps", "kemendagri")) {
  from <- match.arg(from)
  single <- function(z) is.character(z) && length(z) == 1L && !is.na(z)
  if (missing(method) || !single(method) || !method %in% c("sum", "weighted_mean"))
    stop("Choose sum or weighted_mean explicitly.")
  weighted <- method == "weighted_mean"
  if ((weighted && !single(weight)) || (!weighted && !is.null(weight)))
    stop("Provide weight only for weighted_mean.")
  if (!single(code) || !single(value) || !code %in% names(x) ||
      anyDuplicated(c(code, value, by, weight)) ||
      any(by %in% c("bps", "province", "value", "components")))
    stop("Check input column names and grouping conflicts.")
  check_columns(x, c(value, weight))
  n <- nrow(x)
  if (!n || missing(geography) || !is.character(geography) ||
      !length(geography) %in% c(1L, n) ||
      !all(geography %in% c("current38", "historical34")))
    stop("Specify current38 or historical34 for every row.")
  geography <- rep_len(geography, n)
  g <- group_index(x, by)
  if (any(geography != geography[match(g, g)]))
    stop("Mixed geographies within a group. Check by.")
  measures <- as.numeric(x[[value]])
  if (any(is.infinite(measures) | is.nan(measures))) stop("Nonfinite measure.")
  if (weighted) {
    w <- as.numeric(x[[weight]])
    if (any(!is.finite(w) | w <= 0)) stop("Need finite positive weights.")
  }
  if (is.list(x[[code]]) || !is.null(dim(x[[code]]))) stop("Invalid province codes.")
  src <- dest <- rep(NA_character_, n)
  hist <- bps_regions(TRUE)
  hist <- hist[hist$type == "province", ]
  now <- bps_regions()
  now <- now[now$type == "province", ]
  events <- bps_split(now$bps)
  parent <- now$bps
  moved <- events$status == "new_province"
  parent[moved] <- events$old_province[moved]
  for (old in c(TRUE, FALSE)) {
    i <- which((geography == "historical34") == old)
    if (!length(i)) next
    ref <- if (old) hist else now
    z <- bps_convert_code(x[[code]][i], from, ref)
    if (any(z$status != "matched"))
      stop("Unverified province code at input row ", i[which(z$status != "matched")[1]], ".")
    src[i] <- z$bps
    dest[i] <- if (old) z$bps else parent[match(z$bps, now$bps)]
  }
  if (anyDuplicated(paste(g, src))) stop("Duplicate province in group. Check by.")
  key <- paste(g, dest)
  first <- which(!duplicated(key))
  index <- match(key, key[first])
  out <- data.frame(bps = dest[first], province = hist$name[match(dest[first], hist$bps)],
                    value = NA_real_, components = tabulate(index, length(first)),
                    stringsAsFactors = FALSE)
  members <- split(seq_len(n), index)
  for (j in seq_along(first)) {
    i <- members[[as.character(j)]]
    expected <- if (geography[first[j]] == "current38") now$bps[parent == out$bps[j]] else out$bps[j]
    if (!setequal(src[i], expected))
      stop("Incomplete province ", out$bps[j], " near input row ", first[j],
           ". Missing BPS codes: ", paste(setdiff(expected, src[i]), collapse = ", "))
    if ("unit" %in% names(x) && length(unique(x[["unit"]][i])) > 1L)
      stop("Conflicting units within province ", out$bps[j], ".")
    if (anyNA(measures[i])) next
    out$value[j] <- if (weighted) stats::weighted.mean(measures[i], w[i]) else sum(measures[i])
    if (!is.finite(out$value[j])) stop("Nonfinite aggregate.")
  }
  for (nm in by) out[[nm]] <- x[[nm]][first]
  out <- out[c(by, "bps", "province", "value", "components")]
  mapping <- data.frame(input_row = seq_len(n), output_row = index, geography = geography,
                        source_bps = src, target_bps = dest, stringsAsFactors = FALSE)
  attr(out, "bps") <- list(method = method, weight = weight, mapping = mapping)
  out
}
