test_that("BPS cells preserve codes, numeric values and audit data", {
  parse <- function(...) bps_api_cells(list(status = "OK", datacontent = list(...)))
  expect_identical(parse(a = 1L, b = -2.25)$value, c(1, -2.25))
  expect_identical(parse(a = "...")$value, NA_real_)
  x <- parse("001" = 0, b = "...", c = "-", d = NULL, e = "12.50", f = "1,2", g = "abc")
  expect_identical(x$cell_code[1], "001")
  expect_identical(x$value, c(0, NA, NA, NA, 12.5, NA, NA))
  audit <- attr(x, "audit")
  expect_identical(audit$value_raw[5], "12.50")
  expect_identical(audit$status, c("ok", "marker", "marker", "missing", "ok", "ambiguous", "invalid"))
  expect_identical(attr(x, "metadata"), list(status = "OK"))
  expect_error(parse(a = 1, a = 2), "Duplicate")
  expect_error(parse(), "No BPS data")
  expect_error(parse(1), "Missing")
  expect_error(bps_api_cells(list(status = "ERROR")), "failed")
})

test_that("BPS request errors hide the URL", {
  url <- "https://example.invalid/key/test"
  fail <- function(req) stop(req$url)
  expect_error(bps_api_request(url, fail), "^BPS request failed. Check connection, key and IDs.$")
})

api_response <- function(body, status = 200L) {
  httr2::response(status_code = status, body = charToRaw(body),
                  headers = list("content-type" = "application/json"))
}

test_that("public API validates inputs before looking up credentials", {
  withr::local_envvar(BPS_API_KEY = NA_character_)
  for (bad in list(NULL, NA, -1, 1.2, c(1, 2), "1/2", TRUE, matrix(1))) {
    expect_error(bps_api_data(bad), "Invalid")
  }
  for (domain in c("000", "00000", "ABCD", " 0000", "00/0")) {
    expect_error(bps_api_data(145, domain), "Invalid")
  }
  expect_error(bps_api_data(145, th = -1), "Invalid")
  expect_error(bps_api_data(145), "BPS_API_KEY")
  withr::local_envvar(BPS_API_KEY = "   ")
  expect_error(bps_api_data(145, th = 100), "BPS_API_KEY")
})

test_that("the public request preserves leading zeros, period IDs and metadata", {
  withr::local_envvar(BPS_API_KEY = "fake/key")
  body <- paste0('{"status":"OK","data-availability":"available",',
                 '"var":[{"val":145,"label":"Sample"}],',
                 '"datacontent":{"0000123":0,"0000124":null,"0000125":"..."}}')
  seen <- character()
  mock <- function(req) {
    seen <<- c(seen, req$url)
    api_response(body)
  }
  httr2::with_mocked_responses(mock, {
    x <- bps_api_data(145, th = 100)
    y <- bps_api_data("001", domain = "2100")
  })
  expect_identical(seen, paste0("https://webapi.bps.go.id/v1/api/list/model/data/domain/",
                                c("0000/var/145/th/100", "2100/var/001"), "/key/fake%2Fkey"))
  expect_identical(names(x), c("cell_code","value"))
  expect_identical(x$cell_code, c("0000123","0000124","0000125"))
  expect_identical(x$value, c(0, NA_real_, NA_real_))
  expect_identical(attr(x, "audit")$cell_code, x$cell_code)
  expect_identical(attr(x, "audit")$status, c("ok","missing","marker"))
  expect_identical(attr(y, "metadata")$var[[1]]$label, "Sample")
  expect_null(attr(x, "metadata")$datacontent)
})

test_that("HTTP failures do not disclose URL or body, even on redirection", {
  url <- "https://example.invalid/key/private-test-value"
  for (code in c(301L, 302L, 401L, 403L, 404L, 429L, 500L, 503L)) {
    fake <- function(req) api_response(url, code)
    err <- tryCatch(bps_api_request(url, fake), error = identity)
    expect_identical(conditionMessage(err), sprintf("BPS request failed (HTTP %d).", code))
  }
  for (bad in c("", "<html>private-test-value</html>", "{", "null", "[]",
                '{"status":"OK","status":"ERROR"}')) {
    expect_error(bps_api_request(url, function(req) api_response(bad)), "Invalid BPS JSON")
  }
  timeout <- function(req) {
    warning(req$url)
    stop("Timeout ", req$url)
  }
  expect_silent(err <- tryCatch(bps_api_request(url, timeout), error = identity))
  expect_identical(conditionMessage(err), "BPS request failed. Check connection, key and IDs.")
})

test_that("JSON objects preserve duplicate codes for rejection", {
  raw <- '{"status":"OK","datacontent":{"001":1,"001":2}}'
  p <- bps_api_request("https://example.invalid/", function(req) api_response(raw))
  expect_error(bps_api_cells(p), "Duplicate")
  cells <- function(x) bps_api_cells(list(status = "OK", datacontent = x))
  expect_error(cells(list(" " = 1)), "Missing")
  expect_error(cells(list(a = list(1))), "Invalid BPS value")
  expect_error(cells("unexpected"), "Invalid BPS data")
  expect_error(cells(list("a" = 1, " a " = 2)), "Duplicate")
  expect_error(bps_api_cells(list(status = "OK")), "No BPS data")
  expect_error(bps_api_cells(list(datacontent = list(a = 1))), "failed")
})

test_that("locale ambiguity, overflow and missing values have distinct audit states", {
  p <- list(status = "OK", datacontent = list(
    a = "1e3", b = "-0.25", c = " 123 ", d = "1.234,56", e = "1,234.56",
    f = "1e999", g = TRUE, h = " ", i = "1 000", j = "0.329", k = "-"))
  x <- bps_api_cells(p)
  expect_identical(x$value, c(1000, -.25, 123, rep(NA_real_, 6), .329, NA_real_))
  expect_identical(attr(x, "audit")$status, c("ok","ok","ok","ambiguous","ambiguous",
    "invalid","invalid","marker","ambiguous","ok","marker"))
  expect_identical(attr(x, "audit")$value_raw[3], " 123 ")
  p$datacontent <- list(a = NULL, b = NULL)
  expect_identical(bps_api_cells(p)$value, rep(NA_real_, 2))
})

test_that("API decoding preserves large integers for review and detects text underflow", {
  body <- paste0('{"status":"OK","datacontent":{"a":9007199254740993,',
                 '"b":"-1e-999","c":"0e-999","d":"9007199254740991"}}')
  payload <- bps_api_request("https://example.invalid/", function(req)
    httr2::response(headers = list("content-type" = "application/json"),
                    body = charToRaw(body)))
  x <- bps_api_cells(payload)
  audit <- attr(x, "audit")
  expect_identical(audit$value_raw[1], "9007199254740993")
  expect_identical(audit$status, c("precision_loss", "precision_loss", "ok", "ok"))
  expect_identical(x$value, c(NA_real_, NA_real_, 0, 9007199254740991))
})
