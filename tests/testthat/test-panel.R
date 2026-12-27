test_that("wide data becomes an audited, unbalanced panel", {
  w <- data.frame(region = c("01", "02"), APS_2024 = c(80, NA),
                  APS_2025 = c(81, 82), RLS_2024 = c(9, 10))
  d <- bps_long(w)
  p <- bps_panel(d)
  expect_named(p, c("region", "year", "APS", "RLS"))
  expect_identical(p$region, c("01", "01", "02", "02"))
  expect_identical(p$year, rep(2024:2025, 2))
  expect_identical(p$APS, c(80, 81, NA, 82))
  expect_identical(p$RLS, c(9, NA, 10, NA))
  z <- bps_log(p)$cells
  expect_equal(z$input_row, c(1, 2, 4, 5, 3, NA, 6, NA))
  expect_equal(z$status[c(3, 6, 8)], c("missing", "absent", "absent"))
  expect_error(bps_panel(d, strict = TRUE), "2 absent, 1 missing")
  expect_equal(nrow(bps_validate(p, c("region", "year"))), 0)
})

test_that("named tables align by key instead of row order", {
  a <- data.frame(kode = c("01", "02"), th = "2024", n = 1:2, unit = "%")
  b <- data.frame(kode = factor(c("02", "01")), th = 2024, n = 3:4, unit = "tahun")
  p <- bps_panel(list(APS = a, RLS = b), id = "kode", year = "th",
                 value = "n", strict = TRUE)
  expect_identical(p$RLS, c(4, 3))
  expect_identical(p$APS, c(1, 2))
  expect_identical(bps_log(p)$units, c(APS = "%", RLS = "tahun"))
  expect_equal(bps_log(p)$cells$input, c(1, 1, 2, 2))
  expect_equal(bps_log(p)$cells$input_row, c(1, 2, 2, 1))
})

test_that("annual tables stack with exact composite keys", {
  a <- data.frame(region = c("A B", "A", "A"), group = c("C", "B C", "C"),
                  year = 2023, indicator = "rate", value = 1:3, unit = "%")
  b <- transform(a[1, ], year = 2024, value = 4)
  run <- function(x) bps_panel(x, id = c("region", "group"))
  expect_equal(run(list(a, b))$rate, 1:4)
  expect_equal(nrow(run(list(a, b))), 4)
  expect_error(bps_panel(a), "Duplicate")
  expect_error(run(list(a, a)), "table 2, row 1")
  expect_error(run(list(a, transform(b, unit = "orang"))), "Conflicting units")
  expect_error(run(list(x = a, y = transform(b, year = NA_character_))), "Missing")
  expect_error(run(list(x = a, b)), "unnamed")
})

test_that("invalid panel input fails before data can be lost", {
  x <- data.frame(region = "01", year = 2024, indicator = "test", value = 1)
  expect_error(bps_panel(list()), "data frame")
  expect_error(bps_panel(x, id = "year"), "distinct")
  expect_error(bps_panel(x, id = "unknown"), "key")
  expect_error(bps_panel(x, strict = NA), "strict")
  expect_error(bps_panel(x[0, ]), "empty")
  expect_error(bps_panel(transform(x, value = "1,2")), "non-numeric")
  expect_error(bps_panel(transform(x, value = Inf)), "Nonfinite")
  expect_error(bps_panel(transform(x, year = 123)), "four-digit")
  expect_error(bps_panel(transform(x, region = " ")), "Missing")
  expect_error(bps_panel(transform(x, indicator = "year")), "indicator names")
  expect_error(bps_panel(transform(x, indicator = "")), "indicator names")
  expect_error(bps_panel(list(a = rbind(x, transform(x, indicator = "other")))),
               "multiple indicators")
  expect_identical(bps_panel(transform(x, value = NA))$test, NA_real_)
  expect_identical(bps_panel(x)$region, "01")
})

test_that("bundled workbook and file picker hint work", {
  f <- system.file("extdata", "example.xlsx", package = "bpsclean")
  p <- bps_panel(bps_long(bps_auto(f)), id = "Kabupaten/Kota")
  expect_equal(dim(p), c(4, 3))
  expect_equal(p$Penduduk, c(1234.5, NA, 1234.567, 2345.8))
  expect_error(bps_auto(tempfile()), "file.choose", fixed = TRUE)
})

test_that("numeric region codes use full decimal notation", {
  a <- data.frame(region = 100000, year = 2025, value = 7)
  b <- transform(a, region = "100000", value = 9)
  p <- bps_panel(list(A = a, B = b), strict = TRUE)
  expect_identical(p$region, "100000")
  expect_identical(p$B, 9)
  expect_error(bps_panel(list(A = transform(a, region = 2^53))), "safe whole")
})

test_that("named panels cannot hide multiple API variables in disjoint years", {
  d <- data.frame(region = "21", year = 2022:2023, var_id = c("70", "182"), value = 1:2)
  expect_error(bps_panel(list(IPM = d)), "multiple indicators")
  expect_equal(bps_panel(list(IPM = transform(d, var_id = "70")))$IPM, 1:2)
})
