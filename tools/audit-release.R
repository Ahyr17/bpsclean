# Run from the package root. This verifies local files, not legal permissions.
d <- read.dcf("DESCRIPTION")
stopifnot(d[1, "Package"] == "bpsclean", d[1, "License"] == "MIT + file LICENSE",
          file.exists("inst/COPYRIGHTS"))
# Pin the reviewed DeviceRGB fixture. Recheck embedded assets, text and
# rendering before accepting any replacement (including R-generated PDFs).
if (!identical(unname(tools::md5sum("inst/extdata/example.pdf")),
               "8fea9c0b8157d148566c2fe5fcfaddba")) {
  stop("Review example.pdf for embedded assets before release.")
}
lic <- read.dcf("LICENSE")
holder <- lic[1, "COPYRIGHT HOLDER"]
notice <- paste("Copyright (c)", lic[1, "YEAR"], holder)
stopifnot(notice %in% readLines("LICENSE.md"),
          all(vapply(strsplit(holder, " ")[[1]], grepl, logical(1),
                     x = d[1, "Authors@R"], fixed = TRUE)))
read_ref <- function(f) read.csv(file.path("inst/extdata", f), colClasses = "character")
p <- read_ref("provinces38.csv")
h <- read_ref("regions34.csv")
s <- read_ref("splits2022.csv")
for (x in list(p, h)) {
  stopifnot(!anyNA(x), !anyDuplicated(x$bps), !anyDuplicated(x$kemendagri),
            all(nzchar(x$name)), all(substr(x$bps, 1, 2) == x$province),
            all(x$province %in% x$bps[x$type == "province"]))
}
stopifnot(nrow(p) == 38L, all(p$type == "province"), nrow(h) == 548L,
          sum(h$type == "province") == 34L,
          sum(h$type != "province" & !h$province %in% c("91", "94")) == 472L)
# Reconstruct identifiers only, not boundaries. Sources for the four
# additions are documented in release-audit.md. Join on names, not order.
old <- h[h$type == "province", c("name", "bps", "kemendagri")]
added <- data.frame(
  name = c("PAPUA SELATAN", "PAPUA TENGAH", "PAPUA PEGUNUNGAN", "PAPUA BARAT DAYA"),
  bps = c("95", "96", "97", "92"),
  kemendagri = c("93", "94", "95", "96"),
  stringsAsFactors = FALSE
)
expected <- rbind(old, added)
stopifnot(!anyDuplicated(expected$name), !anyDuplicated(p$name),
          setequal(expected$name, p$name))
idx <- match(p$name, expected$name)
stopifnot(identical(p$bps, expected$bps[idx]),
          identical(p$kemendagri, expected$kemendagri[idx]))
ids <- strsplit(s$legacy_bps, " ")
counts <- c("14/2022" = 4, "15/2022" = 8, "16/2022" = 8, "29/2022" = 6)
stopifnot(nrow(s) == 4L, setequal(s$law, names(counts)),
          all(lengths(ids) == counts[s$law]), !anyDuplicated(unlist(ids)),
          setequal(s$new_province, setdiff(p$bps, h$bps[h$type == "province"])),
          all(unlist(ids) %in% h$bps[h$type != "province"]),
          all(substr(unlist(ids), 1, 2) == rep(s$old_province, lengths(ids))))
# Article 3(1) of the four formation laws. Names alone conflate the
# district of Sorong with the city of Sorong.
districts <- function(...) paste("kabupaten", c(...))
members <- list(
  "95" = districts("MERAUKE", "BOVEN DIGOEL", "MAPPI", "ASMAT"),
  "96" = districts("NABIRE", "PUNCAK JAYA", "PANIAI", "MIMIKA", "PUNCAK",
                   "DOGIYAI", "INTAN JAYA", "DEIYAI"),
  "97" = districts("JAYAWIJAYA", "PEGUNUNGAN BINTANG", "YAHUKIMO", "TOLIKARA",
                   "MAMBERAMO TENGAH", "YALIMO", "LANNY JAYA", "NDUGA"),
  "92" = c(districts("SORONG", "SORONG SELATAN", "RAJA AMPAT", "TAMBRAUW",
                     "MAYBRAT"), "kota SORONG")
)
stopifnot(identical(s$law[match(names(members), s$new_province)],
                    c("14/2022", "15/2022", "16/2022", "29/2022")))
for (dest in names(members)) {
  event <- match(dest, s$new_province)
  parent <- h[h$province == s$old_province[event], ]
  labels <- paste(parent$type, parent$name)
  stopifnot(!anyDuplicated(labels))
  rebuilt <- parent$bps[match(members[[dest]], labels)]
  stopifnot(!anyNA(rebuilt), identical(rebuilt, ids[[event]]))
}
decl <- trimws(unlist(strsplit(d[1, c("Imports", "Suggests")], ",")))
for (entry in decl) {
  name <- sub(" .*", "", entry)
  if (!requireNamespace(name, quietly = TRUE)) stop("Unavailable: ", name)
  version <- packageVersion(name)
  if (grepl(">=", entry, fixed = TRUE)) {
    minimum <- sub(".*>= *([0-9.]+).*", "\\1", entry)
    stopifnot(version >= package_version(minimum))
  }
  cat(name, as.character(version), packageDescription(name, fields = "License"), "\n")
}
cat("OK: MIT metadata, 38 provinces, 548 legacy records, 26 moves and",
    length(decl), "direct dependencies.\n")
