export_fixture <- function() {
  data.frame(Kode = c("01", "02", "03"), "Penduduk (%)" = c(1.25, 2, NA),
             "2024" = factor(c("A", "B", "A")), check.names = FALSE)
}

test_that("portable names are unique even after folding and truncation", {
  nm <- c("a", "A", "A!", "2024", "if", "str10", strrep("a", 50), strrep("a", 51))
  z <- export_names(nm)
  expect_false(anyDuplicated(tolower(z)) > 0L)
  expect_true(all(nchar(z) <= 32))
  expect_true(all(grepl("^[a-zA-Z]", z)))
  expect_false(any(z %in% c("if","str10")))
})

test_that("Excel keeps original headers, text codes, and numeric NA", {
  skip_if_not_installed("writexl")
  x <- export_fixture()
  x$label <- c("=1+1", "  nama  ", "Riau")
  f <- tempfile(fileext = ".xlsx")
  m <- bps_export(x, f)
  expect_identical(m$exported, names(x))
  z <- readxl::read_xlsx(f, trim_ws = FALSE)
  expect_identical(z$Kode, x$Kode)
  expect_identical(z$label, x$label)
  expect_equal(z[[2]], x[[2]])
  expect_identical(z[[3]], as.character(x[[3]]))
  expect_error(bps_export(x, f), "already exists")
  expect_error(bps_export(data.frame(n = Inf), tempfile(fileext = ".xlsx")), "nonfinite")
  expect_error(bps_export(data.frame(n = Sys.Date()), tempfile(fileext = ".xlsx")), "classed")
  expect_warning(bps_export(data.frame(id = 1:2, n = c("", "B")),
                            tempfile(fileext = ".xlsx")), "empty strings")
})

test_that("SPSS and Stata preserve values with a variable name map", {
  skip_if_not_installed("haven")
  for (fmt in c("sav","dta")) {
    f <- tempfile(fileext = paste0(".", fmt))
    d <- export_fixture()
    d$flag <- c(TRUE, FALSE, NA)
    d$note <- c("A", NA, "B")
    expect_warning(m <- bps_export(d, f), "Missing text")
    z <- if (fmt == "sav") haven::read_sav(f) else haven::read_dta(f)
    expect_identical(names(z), m$exported)
    expect_identical(m$original, names(d))
    expect_identical(as.character(z$Kode), d$Kode)
    expect_equal(as.numeric(z[[2]]), d[[2]])
    expect_equal(as.numeric(z$flag), c(1, 0, NA))
    expect_equal(as.character(z$note), c("A", "", "B"))
    expect_error(bps_export(d, f), "already exists")
  }
})

test_that("invalid paths and tables are rejected", {
  expect_error(bps_export(data.frame(a = 1), "a.csv"), "xlsx")
  expect_error(bps_export(data.frame(), tempfile(fileext = ".sav")), "nonempty")
  expect_error(bps_export(data.frame(a = 1), file.path(tempfile(), "a.xlsx")), "directory")
})

test_that("export read-back rejects changed integers and nonfinite results", {
  expect_false(export_numbers_match(1000000000000001, 1000000000000000))
  expect_false(export_numbers_match(1.5, Inf))
  expect_false(export_numbers_match(1, NA_real_))
  expect_true(export_numbers_match(c(NA, 1.5), c(NA, 1.5 + 1e-14)))
})
