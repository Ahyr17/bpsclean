test_that("outliers are assessed inside groups without modifying values", {
  x <- data.frame(year = rep(2023:2024, each = 5), rate = c(1:4, 80, 101:105))
  a <- bps_outliers(x, "rate", by = "year")
  expect_identical(which(a$flag), 5L)
  expect_equal(a$upper[1], 7)
  expect_identical(a$value, as.numeric(x$rate))
  expect_equal(a$n, rep(5, 10))
  expect_equal(bps_outliers(x, "rate", "year", "mad")$status[5], "outlier")
  expect_equal(nrow(bps_outliers(x, c("rate","year"))), 20)
})

test_that("nonfinite, small and flat samples are distinct", {
  x <- data.frame(x = c(0, 100, 101, NA, NaN, Inf))
  z <- bps_outliers(x, "x", limits = c(0, 100))
  expect_equal(z$status, c("insufficient","insufficient","outside_range",
                           "missing","nonfinite","nonfinite"))
  expect_equal(which(z$flag), c(3,5,6))
  expect_true(all(bps_outliers(data.frame(x = rep(1, 5)), "x")$status == "zero_spread"))
  expect_error(bps_outliers(x, "x", min_n = 3), "min_n")
  expect_error(bps_outliers(x, "x", multiplier = 0), "positive")
  expect_error(bps_outliers(x, "x", limits = 2:1), "limits")
  expect_error(bps_outliers(x, "x", by = "missing"), "group")
  expect_error(bps_outliers(x, "x", by = "x"), "separate")
})
