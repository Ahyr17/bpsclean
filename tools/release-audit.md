# Release evidence for bpsclean 0.13.0

Reviewed 30 December 2026. Starting local revision 8cdd9fe.
Run `Rscript --vanilla tools/audit-release.R` from the repository root.
See `inst/COPYRIGHTS` for the sources shipped with the package.

## Reference data and distribution assessment

The authorship and year in the MIT files agree. The package references
external R packages by namespace and does not bundle those dependencies.
The code license does not establish rights over source compilations.
CRAN requires clear ownership and the right to distribute in perpetuity.
See https://cran.r-project.org/web/packages/policies.html and
https://cran.r-project.org/web/licenses/MIT.

* The 38 pairs were independently verified on 30 December 2026.
  The original BPSDM report 297 could not be downloaded again. The
  reconstruction below does not require the report or permission to
  reproduce its presentation.
* SIPEDAS returned HTTP 403. Redistribution of that compilation was
  not verified. It is no longer an input to the release candidate.
  This change does not affect earlier archives or Git history.
* Checked the 26 district names and types against Article 3(1) in each
  of Laws 14, 15, 16 and 29 of 2022. The offline audit now checks the
  district sets by law and destination, including both Sorongs. These
  laws establish membership, not the historical numerical identifiers.
  Official copies reviewed on 30 December 2026 include
  https://jdih.maritim.go.id/cfind/source/files/uu/uu-nomor-14-tahun-2022.pdf
  https://jdih.kemenkoinfra.go.id/cfind/source/files/uu/uu-nomor-15-tahun-2022.pdf
  https://jdih.kemenkoinfra.go.id/cfind/source/files/uu/uu-nomor-16-tahun-2022.pdf
  https://jdih.kemenkoinfra.go.id/dokumen/file/uu/uu-29-2022/uu-nomor-29-tahun-2022.pdf
* The two bundled example files identify their observations as simulated.
  The vignette constructs its own sample records. API values are retrieved
  at runtime. Check the terms of the Web API for any commercial use.

## Independent check of provinces38.csv

The 38-row table can be reconstructed from the 34 province identifiers
in the historical regulatory annexes and four additional facts for
the provinces established in 2022. The historical parent codes are
retained identifiers, without a claim of unchanged boundaries. The
four formation laws establish names and membership, not the codes.

* BPS SIRUSA variable 225782 provides the statistical codes.
  https://sirusa.bps.go.id/metadata/variabel/b3cc6636-8cf9-9c1c-6be4-d37e22fc02f0
* Ministry of Home Affairs Decision 300.2.2-2430 of 2025, PDF page 6,
  provides the administrative codes.
  https://peraturan.bpk.go.id/Download/384720/Kepmendagri%20Nomor%20300.2.2-2430%20Tahun%202025.pdf#page=6
* The Ministry of Tourism sectoral statistics guide, PDF page 47,
  corroborates the four new pairs side by side.
  https://api.kemenpar.go.id/storage/app/uploads/public/69e/9c0/17d/69e9c017d4fb6418943074.pdf#page=47

All 38 statistical and administrative mappings agreed after uppercasing
and expanding DI Yogyakarta to Daerah Istimewa Yogyakarta. The offline
audit rebuilds the mapping by name and rejects code or label swaps.
The distributed fields are factual names, identifiers, a type and
a parent code. The matching and schema are the package author's own.
The basis is the distinction between data and protected compilations
in Articles 41(b) and 40(1)(p) of Law 28/2014. No license to reproduce
the agency websites, metadata descriptions or report layouts is claimed.
https://jdih.mahkamahagung.go.id/legal-product/uu-nomor-28-tahun-2014/download/dokumen#page=20

## Historical reference provenance and reproduction

The source inputs are the statutory annexes, not a download of the
SIPEDAS crosswalk. Indonesian Law 28/2014 distinguishes compilations
(Article 40(1)(p)) from data (41(b)) and excludes legislation (42(b)).
Each regulation expressly incorporates its annex. We extract identifiers,
names and types and independently match them. We do not copy the
presentation of the annexes, distribute the PDFs, or rely on a blanket
permission to redistribute government web content. This assessment
covers the historical table and the historical IDs in splits2022.csv.
It does not determine rights to redistribute other versions or products.

For a developer rebuild, place these original files in a separate
scratch directory outside the package. The Python script checks SHA-256
before extraction. Do not change the expected hashes for a replacement
edition without reviewing its layout and resulting matches.

* bps.pdf, BPS Regulation 5/2021, semester 1, district and province
  headers and coding instructions. Use headers rather than the summary
  table, which repeats 61 for Kalimantan Tengah instead of 62.
  https://ppid.bps.go.id/upload/doc/Peraturan_Badan_Pusat_Statistik_Nomor_5_Tahun_2021_tentang_Kode_dan_Nama_Wilayah_Kerja_Statistik_1658133101.pdf
* kem.pdf, Home Affairs Regulation 72/2019, annex A and district
  recapitulations in B.
  https://balaipemdesdilampung.kemendagri.go.id/assets/files/PERMENDAGRI-NO-72-TAHUN-2019.pdf

With Python 3, Rscript and the R package pdftools available, run from
the project root in a terminal (substitute the actual input directory).

```
python tools/build-regions.py PATH_TO_SCRATCH_DIRECTORY
git diff --no-index --ignore-space-at-eol inst/extdata/regions34.csv PATH_TO_SCRATCH_DIRECTORY/regions34.csv
Rscript --vanilla tools/audit-release.R
```

No API key or network access is needed after the two files are available.
The script writes only to the scratch directory. It never reads the
packaged table. Province, district type and normalized spelling identify
509 districts. The five explicit aliases also require evidence of a shared
subdistrict in both annexes. The two editions do not establish common
effective dates or identical boundaries.

| BPS | Home Affairs | Name in BPS | Shared subdistrict |
| --- | --- | --- | --- |
| 1206 | 12.12 | Toba | Balige |
| 1277 | 12.77 | Padangsidimpuan | Padangsidimpuan Tenggara |
| 7108 | 71.09 | Siau Tagulandang Biaro | Siau Barat |
| 7309 | 73.10 | Pangkajene dan Kepulauan | Liukang Tangaya |
| 7503 | 75.04 | Pohuwato | Popayato |

Comparison after generation against ed4a10e found no change in 548 code
pairs, types or parent codes. Five labels changed. The audit reconstructs
the 26 split IDs by parent, name and type and checks their order. Local
tests passed 592 expectations without warnings or skips. R CMD build
rebuilt the vignette. The archive contains the generated table and
attribution, with no source PDFs, generation tools or SIPEDAS references.
The prior five passing CI jobs were on d6f1bcc, before this data change.
See run 5 below for checks on the reconstructed data.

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

## Windows check on 30 December 2026

R 4.5.3 on Windows 11 x64. Built from d45ed0f. A second build from
4eae3cf differed only in the Packaged field. SHA-256 of the tested archive
is D4E8BCBF63E37B45A769943826F290A8F27DB99C1782EAFFDC0AF596F8C618F1.

* R CMD check --as-cran reported 1 error, 2 warnings and 4 notes.
  All 584 test expectations passed with no skips. Examples and vignette
  rebuild passed. Missing pdflatex prevented both PDF manual checks and
  left a .tex file. The qpdf utility and HTML Tidy were unavailable.
  The time service and repository URL checks failed to connect. GitHub
  metadata independently confirmed that the repository is public.
  Remote package indexes were unreachable. Repeat on a connected host.
* A second run without the PDF manual, incoming checks and system clock
  check passed the same tests with one warning for missing qpdf.
  It does not establish a clean full check.
* The manual workflow in .github/workflows/cran-check.yaml has only been
  parsed locally. Run it on the intended revision after authorization.
  Record the five job outcomes and review all notes before submission.

## GitHub Actions run 1, 30 December 2026

https://github.com/Ahyr17/bpsclean/actions/runs/52678189434
Revision b5067f3. All five jobs passed the testthat step and rebuilt
the vignette. Ubuntu and macOS R-release passed with the new submission
note. Windows R-release, Windows R-devel and Ubuntu R-devel failed the
PDF manual check with and without the index. Each reported one error,
one warning and two notes. No exact TeX error was visible in these logs.
The follow-up workflow installs font packages on the affected jobs
and reports selected Rdlatex.log diagnostics. Test this hypothesis on
the new revision before drawing conclusions about the cause.

## GitHub Actions run 2, 30 December 2026

https://github.com/Ahyr17/bpsclean/actions/runs/52679918835
Revision c18806c. Ubuntu R-release passed with the new submission note.
Both Windows jobs and Ubuntu R-devel passed tests, vignette rebuilding
and the PDF build without an index. Each failed the indexed PDF check
with one warning and two notes overall. The filtered Rdlatex output
was empty. This narrows the failure to the indexed build, but does
not prove the indexer was absent. The next revision provisions and
checks makeindex, retains a log excerpt when filtering finds nothing,
and reruns the indexed manual separately for diagnostics on failure.
The main check continues to fail on warnings.
The macOS job was cancelled and supplied no test result.

## Cross-platform checks completed on 30 December 2026

Run 2 ended with the pending macOS job cancelled. In run 3, Windows
release and devel and Ubuntu devel passed. Ubuntu release and macOS
stopped before package testing because makeindex was missing.
https://github.com/Ahyr17/bpsclean/actions/runs/52689628839

Run 4 tested d6f1bcc3bf215ee4df876e684a21d2cd715c502f after provisioning
makeindex on all runners. All five jobs passed R CMD check --as-cran.
https://github.com/Ahyr17/bpsclean/actions/runs/52714250360

| R version | Platforms | Result per job |
| --- | --- | --- |
| 4.6.2 | Windows, Ubuntu, macOS | 0 errors, 0 warnings, 1 NOTE |
| R-devel r91195 | Windows, Ubuntu | 0 errors, 0 warnings, 1 NOTE |

The sole NOTE was "New submission". Each log confirms the reference
audit, examples, testthat, vignette rebuild and indexed PDF manual passed.
The jobs built their own archives. Check the exact submission archive
separately. The source review above supersedes the run 4 data review.

## Candidate 0.13.0 after the historical data rebuild

Run 5 checks 06d4c3accc5bc396559381961abb099fe5752ecc.
https://github.com/Ahyr17/bpsclean/actions/runs/52717586104

Windows, Ubuntu and macOS passed R CMD check --as-cran on R 4.6.2.
Windows and Ubuntu also passed on
R-devel (r91195 on Windows, r91183 on Ubuntu). Each job reported
zero errors, zero warnings and one NOTE ("New submission").
All five jobs passed the examples, tests, vignette rebuild and PDF manual.
Each runner built its own archive.

Local bpsclean_0.13.0.tar.gz SHA-256
A01B8BC886A37BA77F1DE8EB1DE8B4F457683C2E486CBBD082A50D7CECFF30E6

All 85 files checked under R, inst, man, tests and vignettes plus
NAMESPACE, LICENSE, README.md and NEWS.md matched byte for byte (85
total). All 14 source DESCRIPTION fields agreed after whitespace
normalization. R 4.5.3 on Windows installed this archive with tests
into a fresh library. All 592 expectations passed with no skips or
warnings using testthat::test_package. No BPS key was supplied.

On this Windows sandbox, R could load packages but file.access returned
-1 on their metadata in the workspace. Copying the library to the
sandbox temp directory resolved dependency discovery. A partial check
(--as-cran --no-manual with incoming and clock checks disabled) passed
examples and tests but reported 1 WARNING (missing qpdf) and 1 ERROR
(Pandoc could not find templates/default.html). The sandbox also denied
directory junction creation. A separate render of the archived vignette
failed at the # in the sandbox temp path. With TMPDIR under the workspace,
the same Rmd rendered successfully against the installed archive (21,925
bytes). This standalone render does not constitute a clean local check.

## 31 December 2026 | DeviceRGB example and archive checks

Starting local HEAD was 6eb11d4. The public master observed during this
check was 06d4c3a. The five checks in run 5 predate this PDF change.

The original example contained an HP ICC profile whose redistribution
terms were not verified. For this fixture only, object 5 was changed
from an ICCBased color space to DeviceRGB in a temporary copy. Rewriting
both pages with qpdf::pdf_subset dropped the unused profile. Inspection
found just two compressed page streams and no ICCBased reference.
Poppler 26.01.0 produced identical extracted text, word positions and
150 dpi bitmaps for both pages. It logged missing Symbol and ArialUnicode
display fonts on this machine. The release audit accepts the reviewed
fixture and rejected the previous file in a negative control.

Windows 11, R 4.5.3. R CMD build rebuilt the vignette. Compared with
the preceding local tarball, the same 90 files are present. Only the
PDF and the Packaged field in DESCRIPTION changed. The new SHA-256 is
E2616E2D2AEF1F8513D9F5EE37CC0D6561FBD2CD523238FC10A0C5D9A187D73B.

R CMD INSTALL --install-tests into a new library succeeded. The installed
PDF matched the reviewed copy. testthat::test_package passed 592
expectations with zero failures, errors, warnings or skips.

R CMD check --as-cran reported 1 ERROR, 2 WARNINGs and 2 NOTEs.
Examples, all 592 expectations and vignette rebuilding passed with
TMPDIR under the workspace. The PDF manual checks failed with and
without the index. Rd2pdf separately confirmed pdflatex was unavailable.
The qpdf executable was missing (the R package was present). The notes
were missing HTML Tidy and a leftover manual .tex in the check directory.
Repository indexes were unreachable, so remote checks are inconclusive.
A separate --no-manual run with incoming, system clock and dependency
isolation checks disabled finished with just the qpdf warning.

Before submission, repeat the existing manual workflow on the updated
revision and replace the preliminary check paragraph in cran-comments.md
with verified results. Do not use the previous archive.
