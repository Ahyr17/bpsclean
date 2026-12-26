catalog_response <- function(x) {
  httr2::response(headers = list("content-type" = "application/json"),
    body = charToRaw(as.character(jsonlite::toJSON(x, auto_unbox = TRUE))))
}

catalog_page <- function(records, page = 1, pages = 1) {
  catalog_response(list(status = "OK", data = list(list(page = page, pages = pages), records)))
}

cell_fixture <- function() {
  list(status = "OK", var = list(list(val = 70, label = "Example", unit = "%")),
       vervar = list(list(val = "01", label = "A"), list(val = "2", label = "B")),
       turvar = list(list(val = 0)), tahun = list(list(val = 123, label = "2023")),
       turtahun = list(list(val = 0)),
       datacontent = list("017001230" = 12, "27001230" = "..."))
}

test_that("decoding preserves order, audit, missing values and leading zeros", {
  x <- bps_api_cells(cell_fixture())
  y <- bps_decode(x)
  expect_identical(y$vertical_id, c("01", "2"))
  expect_identical(y$vertical, c("A", "B"))
  expect_identical(y$value, c(12, NA_real_))
  expect_identical(y$value_status, attr(x, "audit")$status)
  expect_identical(attr(y, "metadata"), attr(x, "metadata"))
  expect_identical(attr(y, "audit"), attr(x, "audit"))
  expect_true(all(y$unit == "%"))
  expect_error(bps_decode(x[2:1, ]), "aligned")
  expect_error(bps_decode(x, NA), "strict")
  attr(x, "metadata")$var <- NULL
  expect_error(bps_decode(x), "Missing")
})

test_that("unresolved codes never receive guessed dimensions", {
  f <- cell_fixture()
  f$vervar <- list(list(val = 1), list(val = 12))
  f$var <- list(list(val = 23), list(val = 3))
  f$datacontent <- list("12301230" = 1, "123012309" = 2, "1301230" = 3)
  x <- bps_api_cells(f)
  expect_error(bps_decode(x), "ambiguous")
  y <- bps_decode(x, FALSE)
  expect_identical(y$decode_status, c("ambiguous", "unmatched", "ok"))
  expect_identical(y$var_id, c(NA, NA, "3"))
  expect_identical(y$value, c(1, 2, 3))
  f$var[[2]]$val <- 23
  expect_error(bps_decode(bps_api_cells(f)), "duplicate")
})

test_that("catalog validates input before contacting BPS", {
  expect_error(bps_search(" "), "keyword")
  expect_error(bps_variables("00"), "Invalid")
  expect_error(bps_variables(page = 1.5), "page")
  expect_error(bps_download("x", 2023, var = 70), "exactly one")
  expect_error(bps_download(var = 70, year = 123), "four-digit")
})

test_that("paged search rejects incomplete, repeated and nonunique results", {
  withr::local_envvar(BPS_API_KEY = "test")
  mock <- function(req) {
    i <- if (grepl("page=2", req$url)) 2 else 1
    catalog_page(list(list(var_id = i, title = "Example")), i, 2)
  }
  httr2::with_mocked_responses(mock, {
    hits <- bps_search("example")
    expect_identical(hits$var_id, c("1", "2"))
    expect_identical(attr(hits, "pages"), 2L)
    expect_true(all(is.na(hits$unit)))
    expect_equal(nrow(bps_variables()), 1)
    expect_error(bps_search("x", max_pages = 1), "max_pages")
    expect_error(bps_download("x", 2023), "select var")
  })
  httr2::with_mocked_responses(function(req) catalog_page(list(list(var_id = 1))), {
    expect_error(bps_variables(page = 2), "pagination")
  })
  httr2::with_mocked_responses(function(req) catalog_page(rep(list(list(var_id = 1)), 2)), {
    expect_error(bps_search("x"), "duplicate")
  })
  httr2::with_mocked_responses(function(req)
    catalog_response(list(status = "OK", "data-availability" = "list-not-available")), {
    expect_equal(nrow(bps_search("x")), 0)
    expect_error(bps_download("x", 2023), "No BPS")
  })
})

test_that("downloads resolve an exact year and verify returned dimensions", {
  withr::local_envvar(BPS_API_KEY = "test")
  period <- list(th_id = 123, th = "2023", var_id = 70)
  f <- cell_fixture()
  mock <- function(req) {
    if (grepl("domain/type/prov", req$url))
      return(catalog_page(list(list(domain_id = "0100"))))
    if (grepl("model/var/", req$url) && grepl("keyword=a%26b", req$url))
      return(catalog_page(list(list(var_id = 70))))
    if (grepl("model/th/", req$url)) return(catalog_page(list(period)))
    if (grepl("model/data/domain/0000/var/70/th/123/", req$url))
      return(catalog_response(f))
    stop("Unexpected route")
  }
  httr2::with_mocked_responses(mock, {
    expect_identical(bps_domains("prov")$domain_id, "0100")
    y <- bps_download("a&b", 2023)
    expect_identical(y$domain, rep("0000", 2))
    expect_identical(y$th_id, rep("123", 2))
    expect_error(bps_download(var = 70, year = 2024), "unique period")
    expect_error(bps_periods(71), "another variable")
    f$tahun[[1]]$label <- "2022"
    expect_error(bps_download(var = 70, year = 2023), "does not match")
  })
})
