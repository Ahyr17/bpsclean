batch_mock <- function(req, duplicate = FALSE, fail = 0L) {
  var <- if (grepl("/var/70/", req$url)) 70 else 182
  if (grepl("/model/th/", req$url)) {
    records <- list(list(var_id = var, th_id = 122, th = "2022"),
                    list(var_id = var, th_id = 123, th = if (duplicate) "2022" else "2023"))
    body <- list(status = "OK", data = list(list(page = 1, pages = 1), records))
  } else {
    if (fail && var == 70) return(httr2::response(status_code = fail))
    th <- if (grepl("/th/122/", req$url)) 122 else 123
    codes <- paste0(c("01", "02"), var, "0", th, "0")
    cells <- list(var + th, "...")
    names(cells) <- codes
    body <- list(status = "OK", var = list(list(val = var, label = "Example")),
      vervar = list(list(val = "01"), list(val = "02")), turvar = list(list(val = 0)),
      tahun = list(list(val = th, label = as.character(1900 + th))),
      turtahun = list(list(val = 0)), datacontent = cells)
  }
  httr2::response(headers = list("content-type" = "application/json"),
    body = charToRaw(as.character(jsonlite::toJSON(body, auto_unbox = TRUE))))
}

test_that("each variable uses one catalog and all audit rows align", {
  withr::local_envvar(BPS_API_KEY = "fake-secret")
  calls <- 0L
  mock <- function(req) {
    calls <<- calls + 1L
    batch_mock(req)
  }
  httr2::with_mocked_responses(mock, {
    z <- bps_download_many(c(182, 70), 2023:2022)
    expect_identical(calls, 6L)
    expect_identical(z$report$request_id, c("182_2023","182_2022","70_2023","70_2022"))
    expect_identical(z$report$th_id, rep(c("123","122"), 2))
    expect_true(all(z$report$rows == 2 & z$report$non_ok == 1))
    expect_true(all(z$report$status == "ok"))
    expect_named(z$metadata, z$report$request_id)
    expect_null(attr(z$data, "metadata"))
    a <- attr(z$data, "audit")
    expect_identical(a$request_id, rep(z$report$request_id, each = 2))
    expect_identical(a$cell_code, z$data$cell_code)
    expect_identical(a$status, z$data$value_status)
    expect_equal(a$value_raw[2], "...")
    expect_identical(z$data$value, c(305, NA, 304, NA, 193, NA, 192, NA))
    p <- bps_panel(z$data, id = "vertical_id", year = "period", indicator = "var_id")
    expect_equal(p[["70"]], c(193, NA, 192, NA))
  })
})

test_that("missing or ambiguous years never select an arbitrary period", {
  withr::local_envvar(BPS_API_KEY = "fake-secret")
  httr2::with_mocked_responses(function(req) batch_mock(req), {
    expect_error(bps_download_many(70, 2024), "70_2024")
    expect_warning(z <- bps_download_many(70, 2023:2024, on_error = "warn"), "1 of 2")
    expect_identical(z$report$status, c("ok", "unavailable"))
    expect_equal(nrow(z$data), 2)
    expect_named(z$metadata, "70_2023")
  })
  httr2::with_mocked_responses(function(req) batch_mock(req, duplicate = TRUE), {
    expect_warning(z <- bps_download_many(70, 2022, on_error = "warn"), "1 of 1")
    expect_identical(z$report$status, "ambiguous")
    expect_null(z$data)
    expect_length(z$metadata, 0)
  })
})

test_that("failures are isolated and rate limiting halts requests", {
  withr::local_envvar(BPS_API_KEY = "fake-secret")
  httr2::with_mocked_responses(function(req) batch_mock(req, fail = 500L), {
    expect_warning(z <- bps_download_many(c(70,182), 2023, on_error = "warn"), "1 of 2")
    expect_identical(z$report$status, c("data_error", "ok"))
    expect_match(z$report$message[1], "500")
    expect_true(all(z$data$var_id == "182"))
    expect_false(any(grepl("fake-secret", z$report$message)))
  })
  count <- 0L
  httr2::with_mocked_responses(function(req) {
    count <<- count + 1L
    httr2::response(status_code = 429L)
  }, {
    expect_warning(z <- bps_download_many(c(70,182), 2023, on_error = "warn"), "2 of 2")
    expect_identical(count, 1L)
    expect_identical(z$report$status, c("catalog_error","skipped"))
  })
})

test_that("invalid batches fail before networking", {
  withr::local_envvar(BPS_API_KEY = "")
  expect_error(bps_download_many(70, 2023), "BPS_API_KEY")
  expect_error(bps_download_many(c(70,70), 2023), "variable IDs")
  expect_error(bps_download_many("70/1", 2023), "variable IDs")
  expect_error(bps_download_many(70, c(2023,2023)), "years")
  expect_error(bps_download_many(70, 123), "years")
  expect_error(bps_download_many(70, integer()), "years")
  expect_error(bps_download_many(70, 2023, domain = "0"), "domain")
  expect_error(bps_download_many(70, 2023, max_pages = 0), "page")
})
