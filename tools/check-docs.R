# From the package root run Rscript --vanilla tools/check-docs.R
stopifnot(file.exists("DESCRIPTION"), file.exists("_pkgdown.yml"))
for (p in c("curl", "pkgdown", "knitr", "rmarkdown")) {
  if (!requireNamespace(p, quietly = TRUE)) stop("Missing package: ", p)
}
stopifnot(rmarkdown::pandoc_available())
Sys.unsetenv("BPS_API_KEY")
# Skip repository lookups. The first build may download theme assets.
options(pkgdown.internet = FALSE)
# Article rendering needs an installed copy in its own R process.
lib <- tempfile("bpsclean-lib-")
dir.create(lib)
.libPaths(c(lib, .libPaths()))
Sys.setenv(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep))
exe <- if (.Platform$OS.type == "windows") "R.exe" else "R"
status <- system2(file.path(R.home("bin"), exe),
                  c("CMD", "INSTALL", "-l", shQuote(lib), "."))
if (status != 0L) stop("Temporary installation failed.")
library(bpsclean, lib.loc = lib)
site <- basename(tempfile("bpsclean-preview-"))
pkgdown::build_site(pkg = ".", override = list(destination = site),
                    new_process = FALSE, install = FALSE, preview = FALSE)
exports <- getNamespaceExports("bpsclean")
pages <- c("index.html", "articles/getting-started.html", "reference/index.html",
           file.path("reference", paste0(exports, ".html")))
missing <- pages[!file.exists(file.path(site, pages))]
if (length(missing)) stop("Missing pages: ", paste(missing, collapse = ", "))
message("Local preview: ", normalizePath(file.path(site, "index.html")))
message("Checked ", length(exports), " reference pages and tutorial.")
