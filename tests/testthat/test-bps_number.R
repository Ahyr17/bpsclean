test_that("multiplication works", {
  expect_equal(2 * 2, 4)
})

test_that("Indonesian numbers are converted correctly", {

  expect_equal(
    bps_number("1.234,56"),
    1234.56
  )

  expect_equal(
    bps_number("1.000.000"),
    1000000
  )

  expect_equal(
    bps_number("12,5"),
    12.5
  )

  expect_equal(
    bps_number(1234.56),
    1234.56
  )

  expect_true(
    is.na(bps_number(NA_character_))
  )

})
