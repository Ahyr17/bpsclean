test_that("scale, denominator and unit comparisons are distinct", {
  s <- bps_check_units(c("PDRB (Ribu Rp)", "Juta Rupiah", "Rp.", "Rp per kapita",
                         "ton","USD",NA,""), "Rp")
  expect_equal(s$status, c("scale_mismatch","scale_mismatch","ok","basis_mismatch",
                           "unit_mismatch","unknown","missing","missing"))
  expect_equal(s$scale[1:3], c(1000,1e6,1))
  expect_equal(bps_check_units("Rp per kapita per bulan", "Rupiah/kapita/bulan")$status,"ok")
  expect_equal(bps_check_units("Rp/kapita/tahun","Rp/kapita/bulan")$status,"basis_mismatch")
  expect_equal(bps_check_units("orang/km2","jiwa per km2")$status,"ok")
  expect_equal(bps_check_units("APS [%]", "persen")$status,"ok")
  expect_equal(bps_check_units("persen","proporsi")$status,"unit_mismatch")
  expect_equal(bps_check_units(c("orang","jiwa"), "kunjungan")$status,
               rep("unit_mismatch", 2))
  expect_equal(bps_check_units("kg","unknown")$status,"unknown_expected")
  expect_equal(bps_check_units(c("Nilai (Rp) (juta)","Rp/xyz","juta","kg/"),"kg")$status,
               rep("unknown",4))
  expect_equal(nrow(bps_check_units(character(), "kg")), 0)
})

test_that("expected labels align by name without changing input", {
  x <- data.frame("APS (%)" = 80, "RLS (tahun)" = 10, check.names = FALSE)
  y <- bps_check_units(x, c("RLS (tahun)" = "tahun", "APS (%)" = "persen"))
  expect_equal(y$status, c("ok","ok"))
  expect_equal(y$expected, c("persen","tahun"))
  expect_equal(x[[1]],80)
  expect_error(bps_check_units(x, c(bad="Rp")), "Named")
  expect_error(bps_check_units(x, c("Rp","Rp","Rp")), "expected")
  expect_error(bps_check_units(1000, "Rp"), "text")
})

test_that("denominators after closing brackets cannot silently disappear", {
  expect_equal(bps_check_units("Pengeluaran (Rp) per bulan", "Rp")$status, "basis_mismatch")
  expect_equal(bps_check_units("Jumlah [jiwa]/km2", "orang/km2")$status, "ok")
  expect_equal(bps_check_units("Pengeluaran (Rp) per minggu", "Rp")$status, "unknown")
})
