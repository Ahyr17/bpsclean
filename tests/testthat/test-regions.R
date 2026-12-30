test_that("reference keys are unique and round-trip in both directions", {
  r <- bps_regions(TRUE)
  expect_equal(as.integer(table(factor(r$type, levels = c("province", "kabupaten", "kota")))),
               c(34L, 416L, 98L))
  expect_equal(nrow(bps_regions()), 510)
  expect_false(anyDuplicated(r$bps) > 0)
  expect_false(anyDuplicated(r$kemendagri) > 0)
  expect_equal(bps_convert_code(r$bps, ref = r)$kemendagri, r$kemendagri)
  expect_equal(bps_convert_code(r$kemendagri, "kemendagri", r)$bps, r$bps)
  expect_equal(bps_convert_code("9401")$status, "unmatched")
  expect_equal(bps_convert_code("94", ref = r)$kemendagri, "91")
})

test_that("conversion handles formatting and refuses guesses", {
  expect_equal(bps_convert_code(c(2101,2102,2171))$kemendagri, c("21.02","21.01","21.71"))
  expect_equal(bps_convert_code(c("2102","11.10"),"kemendagri")$bps, c("2101","1102"))
  expect_error(bps_convert_code(11.10,"kemendagri"), "text")
  expect_equal(bps_convert_code(c("",NA,"2.1","9999"))$status,
               c("missing","missing","invalid","unmatched"))
  r <- bps_regions()
  x <- bps_convert_code("21", ref = rbind(r, r[r$bps == "21", ]))
  expect_equal(x$status, "ambiguous")
  expect_true(is.na(x$kemendagri))
  expect_equal(nrow(bps_convert_code(character())), 0)
  expect_error(bps_convert_code(21, ref = data.frame(a = 1)), "character")
})

test_that("exact matches respect region type, aliases and province", {
  z <- bps_match_region(c("Bogor","Kota Bogor","Kab. Bogor","Tanjungpinang"))
  expect_equal(z$status, c("ambiguous","exact","exact","exact"))
  expect_equal(z$bps, c(NA,"3271","3201","2172"))
  expect_match(z$candidates[1], "3201.*3271")
  expect_equal(bps_match_region("Kep. Riau",level="province")$bps, "21")
  expect_equal(bps_match_region("Batam", province = "Kepulauan Riau")$bps, "2171")
  expect_equal(bps_match_region("Batam", province = "99")$status,"unknown_province")
  expect_equal(bps_match_region("Batam", province = "14", max_distance = 0)$status,"unmatched")
  expect_equal(bps_match_region("Kabupaten Batam", province = 21)$status, "unmatched")
  expect_equal(nrow(bps_match_region(character())), 0)
})

test_that("fuzzy matching never assigns a code automatically", {
  z <- bps_match_region(c("Batm","Batm","Karimunn",NA,"","xyz"), c(NA,21,21,21,21,21))
  expect_equal(z$status,c("ambiguous","review","review","missing","missing","unmatched"))
  expect_match(z$candidates[2],"BATAM")
  expect_equal(z$distance[2:3], c(1,1))
  expect_true(all(is.na(z$bps) & is.na(z$kemendagri)))
  expect_equal(bps_match_region("Batm",max_distance=0)$status,"unmatched")
  expect_error(bps_match_region("test",max_distance=-1),"non-negative")
  expect_error(bps_match_region("test",province=1:2),"one province")
})

test_that("province filters tolerate prefixes and do not resolve name ties by order", {
  x <- bps_match_region(rep("Batam", 4),
                        c(" 21 ", "Provinsi Kepulauan Riau", "Prov. Kep. Riau", "Provinsi Riau"))
  expect_identical(x$bps, c(rep("2171", 3), NA_character_))
  r <- bps_regions()
  r$name[r$bps == "14"] <- r$name[r$bps == "21"]
  z <- bps_match_region("Batam", province = "Kepulauan Riau", ref = r)
  expect_true(is.na(z$bps))
  expect_identical(z$status, "unknown_province")
})

test_that("qualified district names round-trip in both reference snapshots", {
  for (historical in c(TRUE, FALSE)) {
    ref <- bps_regions(historical)
    d <- ref[ref$type != "province", ]
    z <- bps_match_region(paste(d$type, d$name), province = d$province, ref = ref)
    expect_identical(z$bps, d$bps)
    expect_identical(z$kemendagri, d$kemendagri)
  }
})

test_that("the two regulation annexes resolve spelling differences without guessing", {
  codes <- c("1206", "1277", "7108", "7309", "7503", "6411", "1506", "1507")
  result <- bps_convert_code(codes, ref = bps_regions(TRUE))
  expect_equal(result$kemendagri, c("12.12", "12.77", "71.09", "73.10",
                                    "75.04", "64.11", "15.07", "15.06"))
  expect_equal(result$name[c(1, 6)], c("TOBA", "MAHAKAM ULU"))
  expect_equal(result$name[7:8], c("TANJUNG JABUNG TIMUR", "TANJUNG JABUNG BARAT"))
})

test_that("legacy labels respect type, province and ambiguity", {
  labels <- c("Toba Samosir", "Mahakam Hulu", "Labuhan Batu Selatan")
  expect_equal(bps_match_region(labels, max_distance = 0)$bps, c("1206", "6411", "1222"))
  expect_equal(bps_match_region("Kota Toba Samosir", max_distance = 0)$status, "unmatched")
  expect_equal(bps_match_region("Toba Samosir", province = "21", max_distance = 0)$status,
               "unmatched")
  ref <- subset(bps_regions(), bps == "1206")
  other <- transform(ref, bps = "1299", name = "TOBA SAMOSIR")
  hit <- bps_match_region("Toba Samosir", ref = rbind(ref, other))
  expect_equal(hit$status, "ambiguous")
  expect_true(is.na(hit$bps))
})
