test_that("Indonesian and dot decimals preserve scale", {
  expect_equal(bps_number(c("1.234,56", "1.000.000", "12,5", "2.500", "0", NA)),
               c(1234.56, 1e6, 12.5, 2500, 0, NA))
  expect_equal(bps_number(12.50), 12.5)
  expect_equal(bps_number(c("12.50", "0.329", "1,200.25"), "."), c(12.5, .329, 1200.25))
  expect_equal(bps_number(c("-10 000,2", "1\u00a0000", "12,5**")), c(-10000.2, 1000, 12.5))
  expect_equal(bps_number("74.982 (**)", ","), 74982)
  expect_equal(bps_number("74.982 (**)", "."), 74.982)
  expect_warning(expect_true(is.na(bps_number("12.50"))), "Invalid")
  expect_error(bps_number("1.234", "auto", strict = TRUE), "ambiguous")
  expect_error(bps_number("1.23.45", strict = TRUE), "Invalid")
  expect_equal(bps_number(c("-", "...", "", NA_character_)), rep(NA_real_, 4))
  expect_equal(bps_missing(c("-", "..."), "..."), c("-", NA))
})

test_that("labels remain distinct", {
  expect_equal(bps_region(c(" Kab.  Karimun", "KOTA BATAM", "Kabupaten Bintan", NA)),
               c("Kabupaten Karimun", "Kota BATAM", "Kabupaten Bintan", NA))
  expect_equal(bps_year(c("2023**", "Maret 2025", "2019-2020", NA, "12345")),
               c(2023L, 2025L, NA_integer_, NA_integer_, NA_integer_))
})

test_that("integer text cannot silently lose digits", {
  x <- c("9007199254740993", "10")
  expect_error(bps_number(x, strict = TRUE), "precision loss")
  expect_warning(z <- bps_number("-9.007.199.254.740.993"), "precision loss")
  expect_true(is.na(z))
  expect_equal(bps_number(c("9007199254740992", "9007199254740994,00")),
               c(2^53, 2^53 + 2))
  expect_error(bps_number("9,007,199,254,740,993", ".", strict = TRUE), "precision loss")
  d <- bps_clean(data.frame(n = x))
  expect_identical(d$n, x)
  expect_identical(bps_validate(d)$issue, "precision_loss")
  expect_equal(bps_summary(d)$review, 1)
  expect_error(bps_auto(data.frame(n = x), strict = TRUE), "precision_loss")
  expect_equal(bps_detect(rbind(c("Region","Value"),c("Aceh",x[1]),c("Riau","1")))[[1]], 2)
})

test_that("footnoted missing markers respect the chosen marker list", {
  x <- data.frame(n = c("10", "...*", "-**"))
  d <- bps_clean(x)
  expect_equal(d$n, c(10, NA, NA))
  expect_equal(bps_summary(d)$markers, 2)
  expect_equal(bps_log(d)$changes$original, x$n)
  expect_error(bps_number("-**", markers = "...", strict = TRUE), "Invalid")
  expect_error(bps_number("(12)", strict = TRUE), "Invalid")
})
