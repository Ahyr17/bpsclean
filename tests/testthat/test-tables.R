test_that("merged header levels and metadata are recognized", {
  x <- rbind(c("Provinsi", "APS", NA), c(NA, "2024", "2025"),
             c("(1)", "(2)", "(3)"), c("Aceh", "99,5", "-"),
             c("Metadata Indikator", NA, NA), c("APS", "Definisi", NA))
  expect_equal(bps_header(x[1:2, ]), c("Provinsi", "APS_2024", "APS_2025"))
  expect_equal(bps_detect(x), c(start = 4L, end = 4L))
  expect_equal(nrow(bps_footnote(x)$notes), 2)
  expect_equal(bps_header(rbind(c("a", "a", NA))), c("a", "a_1", "column_3"))
  expect_error(bps_detect(rbind(c("region", "label"))), "Cannot")
  expect_error(bps_detect(x, 4, 2), "Cannot")
  expect_error(bps_detect(x, end = 99), "Invalid")
})

test_that("cleaning preserves identifiers, uncertain values and originals", {
  x <- data.frame(Kode = c("001","002"), Wilayah = c("Kab. Karimun", "Kota Batam"),
                  Gini = c("0.329", "-"), PDRB = c("74.982 (**)", "98.91"),
                  notes = c("abc", "def"), tag = c("01", "02"))
  y <- bps_clean(x)
  expect_equal(y$Gini, c(.329, NA))
  expect_equal(y$Wilayah[1], "Kabupaten Karimun")
  expect_equal(y$Kode, x$Kode)
  expect_equal(y$tag, x$tag)
  expect_equal(y$PDRB, x$PDRB)
  expect_equal(bps_log(y)$original, x)
  expect_equal(bps_validate(y)$issue, "ambiguous")
  expect_equal(bps_clean(x, ".")$PDRB, c(74.982, 98.91))
  expect_error(bps_clean(y), "original")
  expect_error(bps_clean(x, numeric_cols = "bad"), "Unknown")
  expect_equal(bps_validate(bps_clean(data.frame(x = c("-", "..."))))$issue,
               rep("markers_only", 2))
  expect_equal(bps_validate(bps_clean(data.frame(x = c("1", "abc"))))$issue, "invalid")
})

test_that("Excel source locations, numeric cells, footnotes and files survive", {
  f <- system.file("extdata", "example.xlsx", package = "bpsclean")
  raw <- read_bps(f)
  expect_equal(bps_log(raw)$rows, 3:4)
  expect_equal(nrow(bps_log(raw)$notes), 1L)
  d <- bps_clean(raw, ",")
  expect_equal(d[[2]], c(1234.50, 1234.567))
  expect_equal(d[[3]], c(NA, 2345.80))
  expect_equal(nrow(bps_validate(d)), 0L)
  expect_true("-" %in% bps_log(d)$changes$original)
  expect_equal(names(read_bps(f, header = integer())), paste0("V", 1:3))
  expect_error(read_bps(f, header = 3), "Invalid")
  tmp <- tempfile(fileext = ".xlsx")
  file.copy(f, tmp)
  b <- bps_combine(c(f, tmp))
  unlink(tmp)
  expect_equal(nrow(b), 4)
  expect_length(bps_log(b)$files, 2)
  expect_equal(b$.source, rep(basename(c(f, tmp)), each = 2))
  expect_equal(sum(bps_validate(b, names(b)[1])$issue == "duplicate_key"), 2)
  expect_error(bps_combine(c(f, f)), "distinct")
})

test_that("validation reports non-finite values and keys", {
  x <- data.frame(k = c(1, 1, NA), v = c(Inf, Inf, 1), z = NA)
  expect_setequal(bps_validate(x, "k")$issue,
                  c("duplicate_key", "duplicate_row", "missing_key", "empty_column", "nonfinite"))
})

test_that("year-like measures do not hide named districts or create spurious rows", {
  for (label in c("Daerah", "Kabupaten/Kota", "Nama Provinsi", "Pulau", "Kota", "Bulan/Tahun", "Kelompok Komoditas")) {
    x <- rbind(c(label, "2023", "2024"),
               c("Kabupaten Karimun", "2010", "2055"),
               c("Kota Batam", "1350", "1400"))
    expect_equal(bps_detect(x), c(start = 2L, end = 3L))
  }
  x <- rbind(c("Province", "Value"), c("Provinsi Riau", "2020"), c("Aceh", "100"))
  expect_equal(bps_detect(x), c(start = 2L, end = 3L))
  f <- system.file("extdata", "example.xlsx", package = "bpsclean")
  expect_error(read_bps(f, header = c(2,1)), "header")
  expect_error(read_bps(f, header = c(1,1)), "header")
})
