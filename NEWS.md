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
