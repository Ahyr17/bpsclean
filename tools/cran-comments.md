## First submission

bpsclean imports and validates Indonesian statistical tables. It preserves
original statistical markers in an audit log and checks regional codes,
units and totals. Examples and tests run offline without an API key.

## Check results

Before the example PDF color profile was removed, R CMD check --as-cran
on Windows and Ubuntu (R 4.6.2 and R-devel) and macOS (R 4.6.2)
reported 0 errors, 0 warnings and 1 NOTE on each platform and R version.

The only NOTE was "New submission".

## Regional references

The historical crosswalk was constructed independently from the annexes
of BPS Regulation 5/2021 and Ministry of Home Affairs Regulation 72/2019.
The package includes source and attribution notes in inst/COPYRIGHTS.
