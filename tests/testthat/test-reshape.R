test_that("year labels and input coordinates survive reshaping", {
  f <- system.file("extdata", "example.xlsx", package = "bpsclean")
  d <- bps_clean(read_bps(f))
  z <- bps_long(d)
  expect_equal(z$.row, c(1,1,2,2))
  expect_equal(z$.column, rep(names(d)[2:3], 2))
  expect_equal(z$year, rep(2024:2025, 2))
  expect_equal(z$indicator, rep("Penduduk", 4))
  expect_equal(z$value, c(1234.5, NA, 1234.567, 2345.8))
  expect_equal(z[[1]], rep(d[[1]], each = 2))
  expect_null(bps_log(z))
  expect_false(is.null(bps_log(d)))
})

test_that("custom measures and year-only labels do not invent metadata", {
  x <- data.frame("2023" = 3, "2024" = 4, check.names = FALSE)
  expect_true(all(is.na(bps_long(x)$indicator)))
  expect_equal(bps_long(x)$value, c(3, 4))
  expect_equal(nrow(bps_long(x[0, ])), 0)
  a <- data.frame(Kode = "01", Nasi = 4, Teh = 5)
  y <- bps_long(a, c("Teh", "Nasi"))
  expect_equal(y$Kode, rep("01", 2))
  expect_equal(y$value, c(5, 4))
  expect_true(all(is.na(y$year)))
  expect_error(bps_long(a), "Specify")
  expect_error(bps_long(a, "Kode"), "non-numeric")
  expect_error(bps_long(a, c("Nasi", "Nasi")), "distinct")
  expect_error(bps_long(data.frame(value = 1, x_2023 = 1)), "conflicting")
  expect_error(bps_long(data.frame("2022-2025" = 1, check.names = FALSE)), "Specify")
})

test_that("simulated consumption totals preserve missing components", {
  x <- bps_clean(data.frame(Kode = sprintf("%02d", 1:5),
    Total = c("100", "101", "97", "100", "..."),
    Nasi = c("60","60","60","-","60"), Teh = rep("40",5)))
  y <- bps_check_total(x, "Total", c("Nasi", "Teh"), tolerance = 1, id = "Kode")
  expect_equal(y$Kode, x$Kode)
  expect_equal(y$status, c("ok","within_tolerance","mismatch","incomplete","incomplete"))
  expect_equal(y$missing, c(0,0,0,1,1))
  expect_equal(y$detail_sum, c(100,100,100,NA,100))
  expect_equal(y$difference, c(0,1,-3,NA,NA))
  expect_equal(bps_check_total(x,"Total",c("Nasi","Teh"))$status[2], "mismatch")
})

test_that("checks guard against invalid inputs and floating point artefacts", {
  x <- data.frame(t = c(.3, Inf, 1), a = c(.1, .1, NaN), b = .2)
  expect_equal(bps_check_total(x,"t",c("a","b"))$status, c("ok","nonfinite","nonfinite"))
  expect_error(bps_check_total(x,"t","t"), "distinct")
  expect_error(bps_check_total(x,"t","a",tolerance = -1), "tolerance")
  expect_error(bps_check_total(x,"t","unknown"), "distinct")
  expect_error(bps_check_total(x,"t",character()), "detail")
  expect_equal(nrow(bps_check_total(x[0, ], "t", "a")), 0)
})

test_that("indicator titles mentioning provinces are not region columns", {
  d <- data.frame("38 Provinsi" = c("Kab. A", "B"),
                  "Gini Menurut Provinsi_2025" = c("0.329","0.312"),
                  "Tahunan_2025" = c("-", "-"), check.names = FALSE)
  x <- bps_clean(d)
  expect_equal(x[[1]][1], "Kabupaten A")
  expect_equal(x[[2]], c(.329, .312))
  expect_error(bps_long(x), "non-numeric")
  y <- bps_long(bps_clean(d, numeric_cols = names(d)[-1]))
  expect_equal(y$value, c(.329, NA, .312, NA))
})
