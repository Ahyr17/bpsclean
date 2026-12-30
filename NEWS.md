# bpsclean 0.13.0

* Rebuild the historical crosswalk from the 2021 BPS and 2019 Home Affairs
  regulations. All 548 code pairs are unchanged. Five names now follow BPS
  spelling, including Toba and Mahakam Ulu. Older labels still match.

* Export tables to Excel, SPSS and Stata with read-back checks and a
  mapping of original to portable column names. Existing files are protected.

# bpsclean 0.12.0

* Write a self-contained HTML report with missingness, validation issues,
  optional outlier checks and panel coverage.

# bpsclean 0.11.0

* Harmonize province totals or denominator-weighted rates to historical
  boundaries using the separate 34- and 38-province references.

# bpsclean 0.10.0

* Flag outliers with grouped IQR or MAD fences and explicit domain limits.

# bpsclean 0.9.0

* Download multiple variables and calendar years with `bps_download_many()`.
* Track status, cell counts, raw values and metadata by request.
* Reuse the period catalog for each variable and stop further requests
  on HTTP 401, 403 or 429.

# bpsclean 0.8.0

* Add `bps_panel()` to align indicators and years by explicit keys,
  reject duplicate observations and trace missing cells to their inputs.
* Show the missing path and a file picker hint in `bps_auto()`.

# bpsclean 0.7.0

* Add `bps_auto()` to read, clean and validate one data frame, Excel sheet
  or aligned PDF table while retaining source locations and issues.
* Protect text keys from implicit numeric conversion in `bps_auto()`.
* Treat empty and whitespace-only text as missing in key validation.

# bpsclean 0.6.0

* Preview numbered text lines with `bps_pdf_lines()` and import an aligned
  table with `read_bps_pdf()` using the optional pdftools package.
* Preserve source lines, page and column breaks for cleaning audits.
* Include a two-page simulated PDF example.

# bpsclean 0.5.0

* Browse domains, variables and periods with `bps_domains()`, `bps_variables()`
  and `bps_periods()`. Search across catalog pages with `bps_search()`.
* Decode observed cell codes with `bps_decode()` while preserving audit data.
* Download by calendar year with `bps_download()`. Multiple matches require
  an explicit variable ID.

# bpsclean 0.4.0

* Add `bps_api_data()` for BPS dynamic tables with character cell codes,
  double values, a cell-level audit and response metadata.
* Validate inputs, reject duplicate codes, and report HTTP failures without
  printing the request URL.
* Add offline HTTP and JSON tests and a separate opt-in live check.

# bpsclean 0.3.0

* Supply 38 province code pairs and retain the historical 34-province
  snapshot separately. Current Papua district codes remain unassigned.
* Add `bps_split()` for the four Papua province splits in 2022.
* Add `bps_check_units()` to flag scale, denominator and unit mismatches.
* The historical data file moved from regions.csv to regions34.csv.
  Prefer bps_regions(historical = TRUE) to direct file access.

# bpsclean 0.2.0

* Add offline BPS and Kemendagri province and district code lookups.
* Separate the historical Papua reference from the default lookup.
* Suggest region names with type and province filters and flag ambiguous matches.

# bpsclean 0.1.2

* Reshape measures with `bps_long()` and retain input row and column references.
* Check published totals with `bps_check_total()`, including missing values
  and configurable absolute tolerance.

# bpsclean 0.1.1

* Summarize missing values, markers and flagged cells per column with `bps_summary()`.
* Read multiple sheets into a named list with `read_bps_sheets()`.
* Detect tables where only the first column contains numeric measurements.

# bpsclean 0.1.0

* Read Excel tables with stacked headers and separate source notes.
* Parse decimal and grouping separators with explicit ambiguity checks.
* Preserve source rows and cleaning decisions for review.
* Validate keys and combine compatible Excel workbooks.
* Include a simulated workbook and offline regression tests.
