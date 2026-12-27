test_that("reports escape labels, summarize all issues and omit raw data", {
  d <- data.frame(id = c("private", "private", "private", "x", "y"), n = c(1:4, NA))
  names(d)[2] <- "x & <script>"
  f <- tempfile(fileext = ".html")
  path <- bps_report(d, f, key = "id", cols = names(d)[2], title = "<script>", max_issues = 1)
  expect_true(file.exists(path))
  html <- paste(readLines(path, encoding = "UTF-8"), collapse = " ")
  expect_match(html, "x &amp; &lt;script&gt;", fixed = TRUE)
  expect_false(grepl("<script>|private", html))
  expect_match(html, "20.00%", fixed = TRUE)
  expect_match(html, "Menampilkan 1 dari 2")
  expect_match(html, "duplicate_key")
  expect_match(html, "IQR")
  expect_error(bps_report(d, f), "already exists")
  expect_error(bps_report(d, "x.txt"), "html")
  expect_error(bps_report(d, tempfile(fileext = ".html"), max_issues = -1), "max_issues")
})

test_that("automatic cleaning and panel keys reach HTML", {
  p <- bps_panel(bps_long(data.frame(region = "01", A_2024 = 1, B_2025 = 2)))
  f <- tempfile(fileext = ".html")
  bps_report(p, f)
  html <- paste(readLines(f), collapse = " ")
  expect_match(html, "absent")
  expect_match(html, "region, year")
  expect_match(html, "Tidak ada temuan")
})

test_that("reports suppress stale panel counts and locate flags without values", {
  render <- function(x, ...) {
    f <- tempfile(fileext = ".html")
    on.exit(unlink(f))
    bps_report(x, f, ...)
    paste(readLines(f, encoding = "UTF-8"), collapse = " ")
  }
  p <- bps_panel(bps_long(data.frame(region = "01", A_2024 = 1, B_2025 = 2)))
  expect_false(grepl("Panel:", render(p[1, ])))
  p$A[1] <- NA_real_
  expect_false(grepl("Panel:", render(p)))
  d <- data.frame(n = c(1:7, 998877))
  names(d) <- "<x>"
  html <- render(d, cols = "<x>")
  expect_match(html, "<td>8</td><td>&lt;x&gt;</td><td>outlier</td>", fixed = TRUE)
  expect_false(grepl("998877|<x>", html))
  limited <- render(d, cols = "<x>", max_issues = 0)
  expect_match(limited, "Menampilkan 0 dari 1 sel")
  expect_false(grepl("<td>outlier</td>", limited))
})
