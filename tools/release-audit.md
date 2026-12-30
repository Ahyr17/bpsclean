# Release evidence for bpsclean 0.13.0

Reviewed 30 December 2026. Starting local revision 8cdd9fe.
Run `Rscript --vanilla tools/audit-release.R` from the repository root.
See `inst/COPYRIGHTS` for the sources shipped with the package.

## Decision pending on redistribution

The authorship and year in the MIT files agree. The package references
external R packages by namespace and does not bundle those dependencies.
The code license does not establish rights over source compilations.
CRAN requires clear ownership and the right to distribute in perpetuity.
See https://cran.r-project.org/web/packages/policies.html and
https://cran.r-project.org/web/licenses/MIT.

* The 38 BPS codes and names match the province list in SIRUSA variable
  225782, ignoring case. This checks only the BPS side of the crosswalk.
* The BPSDM report download failed during the review. The Kemendagri
  column still needs an independent source check and an assessment of
  reuse terms. The SIPEDAS endpoints returned HTTP 403. No explicit
  redistribution terms for the historical compilation were verified.
  Access failure alone does not establish any prohibition.
* The split IDs refer to the four formation laws. The crosswalk uses
  historical SIPEDAS identifiers. Counts of 4, 8, 8 and 6 and parent
  membership were checked locally. A row-level independent comparison of
  each district against the legal texts remains outstanding.
* The two bundled example files identify their observations as simulated.
  The vignette constructs its own sample records. API values are retrieved
  at runtime. Check the terms of the Web API for any commercial use.

Before submitting, record a defensible redistribution basis for the
regional compilations, including any required attribution and conditions.
If that cannot be established, replace the affected material with a
documented, independently sourced mapping whose redistribution is allowed.
Recheck any dependent functions, tests and claims about coverage.
Do not infer a blanket license from public access, or assume a ban from
the lack of a visible license.

## Sources for the legal and statistical review

- https://peraturan.go.id/files/uu28-2014bt.pdf (arts. 40 to 43, data,
  compilations and government works)
- https://peraturan.go.id/id/uu-no-14-tahun-2022
- https://peraturan.go.id/id/uu-no-15-tahun-2022
- https://peraturan.go.id/id/uu-no-16-tahun-2022
- https://peraturan.go.id/id/uu-no-29-tahun-2022
- https://webapi.bps.go.id/developer/

## Installed dependencies examined on Windows with R 4.5.3

| Scope | Packages | License field |
| --- | --- | --- |
| Imports | httr2 1.3.0, jsonlite 2.0.0, readxl 1.6.0 | MIT + file LICENSE |
| Imports | stats, tools, utils | Part of R 4.5.3 |
| Suggests | haven 2.5.5, pdftools 3.9.1, testthat 3.3.2, withr 3.0.2 | MIT + file LICENSE |
| Suggests | writexl 2.0.1 | BSD_2_clause + file LICENSE |
| Suggests | knitr 1.51, rmarkdown 2.31 | GPL and GPL-3 respectively |

The audit covers direct declarations and installed package metadata.
It does not certify transitive dependencies or the distribution rights
for web assets. pkgdown is a development tool outside the source archive.
Keep site output local until a separate publication decision.
