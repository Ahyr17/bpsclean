test_that("all 38 verified provinces map to 34 without losing totals", {
  r <- subset(bps_regions(), type == "province")
  x <- data.frame(code = r$bps, n = seq_len(38))
  z <- bps_harmonize(x, "code", "n", "current38", "sum")
  expect_equal(nrow(z), 34)
  expect_equal(sum(z$value), sum(x$n))
  expect_setequal(z$bps, subset(bps_regions(TRUE), type == "province")$bps)
  expect_equal(z$components[match(c("91","94"), z$bps)], c(2,4))
  expect_equal(bps_log(z)$mapping$target_bps, z$bps[bps_log(z)$mapping$output_row])
  x$code <- r$kemendagri
  expect_equal(bps_harmonize(x, "code", "n", "current38", "sum", from = "kemendagri"), z)
})

test_that("denominators and explicit historical years are respected", {
  x <- data.frame(code = c("91","91","92"), yr = c(2020,2024,2024),
                  rate = c(20,10,30), pop = c(400,100,300))
  geo <- c("historical34", "current38", "current38")
  run <- function(x) bps_harmonize(x,"code","rate",geo,"weighted_mean","yr","pop")
  expect_equal(run(x)$value, c(20,25))
  expect_equal(run(x)$components, 1:2)
  expect_error(run(transform(x, pop = 0)), "positive")
  expect_error(run(transform(x, yr = 1)), "Mixed")
  expect_error(run(transform(x, unit = c("%","%","persons"))), "Conflicting")
  x$rate[2] <- NA
  expect_true(is.na(run(x)$value[2]))
})

test_that("partial and unverified geographies cannot be silently summed", {
  go <- function(v) bps_harmonize(data.frame(b = v, n = 1), "b","n","current38","sum")
  expect_error(go("94"), "95, 96, 97")
  expect_error(go("92"), "Incomplete")
  expect_error(go(c("11","11")), "Duplicate")
  expect_error(go("2101"), "Unverified")
  expect_error(go("99"), "Unverified")
  x <- data.frame(b = "95", n = 1)
  expect_error(bps_harmonize(x,"b","n","historical34","sum"), "Unverified")
  expect_error(bps_harmonize(x,"b","n","current38"), "explicitly")
  expect_error(bps_harmonize(x,"b","n","current38","weighted_mean"), "weight")
})
