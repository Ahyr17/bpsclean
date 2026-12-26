test_that("38 province identities and code pairs are independent of the old snapshot", {
  r <- bps_regions()
  p <- r[r$type == "province", ]
  expect_equal(nrow(p), 38)
  expect_equal(nrow(r) - nrow(p), 472)
  expect_equal(anyDuplicated(r$bps), 0L)
  expect_equal(anyDuplicated(r$kemendagri), 0L)
  expect_true(all(r$province %in% p$bps))
  expect_equal(bps_convert_code(p$kemendagri, "kemendagri")$bps, p$bps)
  expect_equal(bps_convert_code(p$bps)$kemendagri, p$kemendagri)
  expect_equal(p$bps, strsplit(paste("11 12 13 14 15 16 17 18 19 21 31 32 33 34 35 36 51 52 53",
    "61 62 63 64 65 71 72 73 74 75 76 81 82 91 92 94 95 96 97"), " ")[[1]])
  expect_equal(p$kemendagri, c(p$bps[1:32], "92","96","91","93","94","95"))
  expect_equal(bps_match_region(c("Papua Barat Daya","Papua Pegunungan"),
                                level = "province")$bps, c("92","97"))
  expect_equal(bps_convert_code(c("95","92"), ref = bps_regions(TRUE))$status,
               rep("unmatched",2))
  expect_equal(bps_convert_code(c("91.01","93.01","96.71"), "kemendagri")$status,
               rep("unmatched",3))
})

test_that("splits distinguish parents, new provinces and unsupported codes", {
  a <- bps_split(c("91","94","92","95","96","97","21","9401",NA,"9"))
  expect_equal(a$status, c("parent","parent",rep("new_province",4),
                           "outside_scope","unmatched","missing","invalid"))
  expect_equal(a$successors[1:2], c("91|92","94|95|96|97"))
  expect_true(all(is.na(a$new_province[1:2])))
  expect_equal(a$old_province[3:6], c("91","94","94","94"))
  expect_equal(a$law[3:6], c("29/2022","14/2022","15/2022","16/2022"))
  expect_equal(bps_split("94", "kemendagri")$name, "PAPUA TENGAH")
  expect_equal(bps_split("94", "bps")$name, "PAPUA")
  expect_equal(nrow(bps_split(character())), 0)
  expect_error(bps_split("91", historical = NA), "historical")
})

test_that("all 26 historical districts are tied to the correct legal groups", {
  r <- bps_regions(TRUE)
  old <- r[r$province %in% c("91","94") & r$type != "province", ]
  m <- bps_split(old$bps, historical = TRUE)
  expect_equal(sum(m$status == "retained_district"),16)
  expect_equal(sum(m$status == "moved_district"),26)
  expect_equal(m$new_province, bps_split(old$kemendagri, "kemendagri", TRUE)$new_province)
  expect_setequal(m$name[m$new_province == "95"], c("MERAUKE","BOVEN DIGOEL","MAPPI","ASMAT"))
  expect_setequal(m$name[m$new_province == "96"], c("NABIRE","PUNCAK JAYA","PANIAI","MIMIKA",
                                                   "PUNCAK","DOGIYAI","INTAN JAYA","DEIYAI"))
  expect_setequal(m$name[m$new_province == "97"], c("JAYAWIJAYA","PEGUNUNGAN BINTANG",
    "YAHUKIMO","TOLIKARA","MAMBERAMO TENGAH","YALIMO","LANNY JAYA","NDUGA"))
  expect_equal(sort(m$name[m$new_province == "92"]), sort(c("SORONG","SORONG SELATAN",
    "RAJA AMPAT","TAMBRAUW","MAYBRAT","SORONG")))
  expect_true(all(bps_split(old$bps)$status == "unmatched"))
})
