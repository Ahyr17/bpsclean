# bpsclean

[Dokumentasi bahasa Indonesia](https://github.com/Ahyr17/bpsclean/blob/master/README.id.md)

Read tables from Statistics Indonesia (BPS), check how individual cells
were interpreted and combine indicators by region and year. This independent
R package has no official affiliation with BPS.

## Installation

From a local checkout, run `install.packages(".", repos = NULL, type = "source")`
with the dependencies in DESCRIPTION installed. To install the development
version from GitHub, use `remotes::install_github("Ahyr17/bpsclean")`.
The examples below target version 0.13.0.

## Clean a table offline

A district code such as `"01"` should keep its leading zero. A value such as
`"1.234"` needs a decision about the decimal separator. In this example the
source uses a comma for decimals and a dot for thousands.

```r
library(bpsclean)
raw <- data.frame(code = c("01", "02", "03"),
                  amount = c("1.234,50", "1.234", "..."))
x <- bps_auto(raw, key = "code", numeric_cols = "amount", decimal = ",")
x
bps_summary(x)
bps_log(x)$changes
stopifnot(identical(x$code, raw$code), identical(x$amount, c(1234.5, 1234, NA)))
```

The third observation remains in the table with a missing amount. Check the
publication legend before treating a symbol as missing. Pass `markers` to
override the defaults. With `decimal = "auto"`, ambiguous text can keep a
whole column as text. Inspect `bps_log(x)$issues` and rerun on the original
input. Use `strict = TRUE` to stop on validation issues.

Use `bps_number()` for a vector. It defaults to Indonesian notation.
For an imported table, call `bps_clean()` before `bps_summary()`. Inspect
the log before sorting or filtering. Parsing issues use source positions,
while duplicate and key checks refer to output rows. An RDS file preserves
attributes and may include the original observations.

## Read Excel and PDF files

Both files below ship with the package. For a workbook with several sheets,
specify `sheet` or read each sheet separately. Use `bps_combine()` to stack
workbooks with matching columns and types.

```r
book <- system.file("extdata", "example.xlsx", package = "bpsclean")
table1 <- bps_auto(book, key = "Kabupaten/Kota")
bps_log(table1)$issues
sheets <- read_bps_sheets(book, clean = TRUE)
names(sheets)
```

Install the optional package `pdftools` for PDFs. Preview a page, select
the header and body lines, then check the column breaks against the source.

```r
if (requireNamespace("pdftools", quietly = TRUE)) {
  path <- system.file("extdata", "example.pdf", package = "bpsclean")
  bps_pdf_lines(path, page = 2)
  tab <- read_bps_pdf(path, page = 2, header = 1, start = 2, end = 3)
  bps_log(tab)$breaks
  bps_clean(tab)
}
```

PDF extraction requires aligned text and one line per record. Scans need
OCR first. If a download fails the PDF signature check, verify that the
saved file contains the publication rather than a web page.

## Combine indicators by region and year

```r
wide <- data.frame(code = c("01", "02"), APS_2024 = c(81, 80),
                   APS_2025 = c(82, 83), RLS_2024 = c(9, NA))
panel <- bps_panel(bps_long(wide), id = "code")
panel
subset(bps_log(panel)$cells, status != "observed")
```

An explicit NA in RLS for 2024 is recorded as `missing`. No RLS column
was supplied for 2025, so those cells are `absent`. Both appear as NA.
Use `strict = TRUE` to reject either case. Region-year pairs missing from
every input are never created. Include all identifying dimensions in
`id`, such as region and sex. A named list of tables can supply one
indicator per table. Duplicate observations and conflicting unit labels
within an indicator stop the conversion.

## Download district indicators from the BPS Web API

This section requires internet access and a personal key from the
[BPS Web API](https://webapi.bps.go.id/documentation/). Set `BPS_API_KEY`
in your user-level .Renviron file and restart R. Keep credentials and
request URLs out of scripts, logs and bug reports.

Use `bps_domains("prov")` to find service domains. Search within the target
domain with `bps_search("penduduk miskin", domain = "2100")`. Variable IDs
are specific to the service. The example uses the Riau Islands domain,
March poverty rates, regional GDP per capita at constant prices and mean
years of schooling. Check the current labels, units and periods before
reusing this selection.

```r
if (interactive() && nzchar(Sys.getenv("BPS_API_KEY"))) {
  ids <- c(poverty = 39, grdp = 642, schooling = 181)
  batch <- bps_download_many(unname(ids), years = 2024, domain = "2100")
  print(batch$report)
  districts <- c("Karimun", "Bintan", "Natuna", "Lingga",
                 "Kepulauan Anambas", "Batam", "Tanjungpinang")
  d <- subset(batch$data, vertical %in% districts &
                (var_id != "39" | subperiod == "Maret"))
  d$indicator <- names(ids)[match(d$var_id, ids)]
  units <- c(poverty = "Persen", grdp = "Ribu Rupiah", schooling = "Tahun")
  stopifnot(setequal(d$vertical, districts), nrow(d) == 21,
            all(d$value_status == "ok"), all(d$unit == units[d$indicator]))
  kepri <- bps_panel(d, id = "vertical", year = "period", strict = TRUE)
  print(kepri)
}
```

The example retains thousands of rupiah. To express regional GDP per
capita in millions, divide by 1,000 and update the unit in your analysis.
With `on_error = "warn"`, check every request in `batch$report` before
using partial results. A successful request can still contain missing cells.
Inspect `attr(batch$data, "audit")` using both request ID and cell code.

For one year, `bps_download()` resolves the calendar year. The lower-level
`bps_api_data()` takes a period ID from `bps_periods()`. Decode composite
cell codes with `bps_decode()` before interpreting their dimensions.
The vertical dimension may contain categories other than regions.
Check `decode_status` separately from `value_status`. Only values marked
`ok` become numbers. The audit retains the text after JSON decoding.

## Check regional codes and boundaries

```r
bps_convert_code(c("2101", "2102", "2171"))
bps_match_region(c("Kab. Karimun", "Batm"), province = "21")
bps_split(c("94", "95", "92", "21"))
```

Keep identifiers as text. Verify suggestions marked `review` against the
publication. The default reference pairs 38 provinces and includes 472
legacy district pairs outside Papua. The district records have no verified
row-level validity dates. The separate `bps_regions(historical = TRUE)`
snapshot covers 34 provinces and 514 districts. Check the geographical
coverage of the source before using `bps_harmonize()`. Sum additive counts
and use appropriate denominator weights for rates. An observation year
alone cannot determine the boundary definition.

The province pairs draw on [BPS SIRUSA](https://sirusa.bps.go.id/metadata/variabel/b3cc6636-8cf9-9c1c-6be4-d37e22fc02f0)
and [Kemendagri report 297, page 53](https://bpsdm.kemendagri.go.id/getdownloadlaporan/297#page=53).
The historical crosswalk matches [BPS Regulation 5/2021](https://ppid.bps.go.id/upload/doc/Peraturan_Badan_Pusat_Statistik_Nomor_5_Tahun_2021_tentang_Kode_dan_Nama_Wilayah_Kerja_Statistik_1658133101.pdf)
(first semester of 2021) to [Home Affairs Regulation 72/2019](https://balaipemdesdilampung.kemendagri.go.id/assets/files/PERMENDAGRI-NO-72-TAHUN-2019.pdf).
The names follow BPS. The two sources cover different dates.
The installed COPYRIGHTS file documents the sources and scope.
The [Indonesian reference notes](https://github.com/Ahyr17/bpsclean/blob/master/README.id.md)
include source links, coverage limits and the laws on the 2022 splits.

## Review results and export

```r
bps_check_units(c("PDRB (Ribu Rp)", "Juta Rupiah"), "Rp")
d <- data.frame(code = letters[1:6], rate = c(72, 74, 75, 76, 97, 103))
subset(bps_outliers(d, "rate", limits = c(0, 100)), flag)
report <- tempfile(fileext = ".html")
bps_report(d, report, key = "code", cols = "rate")
if (requireNamespace("writexl", quietly = TRUE)) {
  path <- tempfile(fileext = ".xlsx")
  bps_export(d, path)
}
```

Unit checks compare explicit labels, scales and denominators without
changing the data. Check published totals with `bps_check_total()`.
The offline HTML report is in Indonesian. It separates validation issues
from statistical flags. The custom limits above apply to the separate
outlier check. Inspect flagged observations before making edits.

Use a new path for each report or export. Excel requires `writexl`.
SPSS and Stata require `haven`. Keep the returned name mapping and save
the audit separately. Only data columns are exported.

## Development

Run `devtools::document()`, `devtools::test()` and `devtools::check()`
from the project directory. Report issues with a small anonymized example
and the expected output in the [issue tracker](https://github.com/Ahyr17/bpsclean/issues).
