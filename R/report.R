output_path <- function(path, formats) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !tolower(tools::file_ext(path)) %in% formats)
    stop("Expected a path ending in ", paste(formats, collapse = ", "), ".")
  if (!dir.exists(dirname(path))) stop("Output directory does not exist.")
  if (file.exists(path)) stop("Output already exists. Choose a new path.")
  file.path(normalizePath(dirname(path), mustWork = TRUE), basename(path))
}

html_escape <- function(x) {
  s <- gsub("&", "&amp;", enc2utf8(as.character(x)), fixed = TRUE)
  s <- gsub("<", "&lt;", s, fixed = TRUE)
  gsub(">", "&gt;", s, fixed = TRUE)
}

#' Write an offline data quality report in Indonesian
#'
#' @param x A nonempty flat data frame. Use unmodified results for audit data.
#' @param path New HTML file in an existing directory. Never overwritten.
#' @param key Key columns for bps_validate. Defaults to the stored key.
#' @param cols Optional numeric column names to check with bps_outliers.
#' @param by,method Grouping columns and method for bps_outliers.
#' @param title Report title.
#' @param max_issues Maximum details per section (validation and flagged cells).
#'   Counts cover all rows.
#' @return The output path, invisibly. The standalone report contains
#'   column names, counts and issue locations but no raw observations.
#'   Missingness counts NA including NaN, not blank text or unparsed markers.
#'   Outliers are shown separately from validation issues. Panel counts are
#'   omitted if the stored dimensions or missingness no longer match.
#' @examples
#' d <- data.frame(region = c("A", "B"), value = c(11, NA))
#' f <- tempfile(fileext = ".html")
#' bps_report(d, f, key = "region")
#' unlink(f)
#' @family quality checks
#' @export
bps_report <- function(x, path, key = bps_log(x)$key, cols = NULL, by = character(),
                       method = c("iqr", "mad"), title = "Kualitas data",
                       max_issues = 100L) {
  path <- output_path(path, c("html", "htm"))
  if (!is.data.frame(x) || !nrow(x) || !ncol(x) || anyDuplicated(names(x)) ||
      any(blank(names(x))) || any(vapply(x, function(v) is.list(v) ||
        !is.null(dim(v)), logical(1)))) stop("Supply a nonempty flat table with unique names.")
  if (!is.character(title) || length(title) != 1L || blank(title)) stop("Invalid title.")
  if (!is.numeric(max_issues) || length(max_issues) != 1L || !is.finite(max_issues) ||
      max_issues < 0 || max_issues != floor(max_issues)) stop("Invalid max_issues.")
  if (!is.null(key) && (!is.character(key) || anyDuplicated(key))) stop("Invalid key.")
  method <- match.arg(method)
  issues <- bps_validate(x, key)
  missing <- vapply(x, function(z) sum(is.na(z)), numeric(1))
  pct <- 100 * missing / nrow(x)
  flagged <- rep("-", ncol(x))
  locations <- NULL
  if (!is.null(cols)) {
    flags <- bps_outliers(x, cols, by, method)
    hits <- utils::head(flags[flags$flag, , drop = FALSE], max_issues)
    if (any(flags$flag)) locations <- c(
      paste0("<p>Menampilkan ", nrow(hits), " dari ", sum(flags$flag), " sel yang ditandai.</p>"),
      if (nrow(hits)) c(
        "<article><table><thead><tr><th>Baris</th><th>Kolom</th><th>Status</th></tr></thead><tbody>",
        paste0("<tr><td>", hits$row, "</td><td>", html_escape(hits$column),
               "</td><td>", html_escape(hits$status), "</td></tr>"),
        "</tbody></table></article>"))
    flagged[match(cols, names(x))] <- tabulate(match(flags$column[flags$flag], cols),
                                               nbins = length(cols))
  }
  rows <- paste0("<tr><th scope='row'>", html_escape(names(x)), "</th><td>",
    html_escape(vapply(x, function(z) class(z)[1], character(1))), "</td><td>",
    missing, "</td><td><meter min='0' max='100' value='", sprintf("%.2f", pct),
    "'></meter> ", sprintf("%.2f%%", pct), "</td><td>", flagged, "</td></tr>")
  show <- utils::head(issues, max_issues)
  details <- if (nrow(show)) paste0("<tr><td>", ifelse(is.na(show$row), "-", show$row),
    "</td><td>", html_escape(show$column), "</td><td>", html_escape(show$issue),
    "</td></tr>")
  heading <- html_escape(title)
  card <- function(n, label) paste0("<div><strong>", n, "</strong>", label, "</div>")
  tally <- function(z) {
    counts <- table(z)
    paste(html_escape(names(counts)), as.integer(counts), sep = " &times; ", collapse = " &middot; ")
  }
  doc <- c("<!doctype html><html lang='id'><meta charset='utf-8'>",
    "<meta name='viewport' content='width=device-width, initial-scale=1'>",
    paste0("<title>", heading, "</title>"),
    "<style>body{font:16px/1.55 system-ui;color:#153149;background:#f1f6f7;margin:0}
    main{max-width:980px;margin:auto;padding:4vw}b,h2{color:#09685f}h1{line-height:1.2}
    section{display:flex;flex-wrap:wrap;gap:12px}section div{flex:1;min-width:120px;
    background:#12334a;color:white;border-radius:10px;padding:16px}
    strong{display:block;font-size:1.8em;color:#92ebce}article{overflow:auto}
    table{width:100%;background:white;border-collapse:collapse;text-align:left}
    td,th{padding:10px;border-bottom:1px solid #d8e2e5}thead{background:#dceced}
    meter{width:6em}tr{break-inside:avoid}h2{margin:1.4em 0 .4em}
    @media print{body,section div,strong{background:white;color:black}article{overflow:visible}}
    </style><main><b>bpsclean &nbsp; / &nbsp; PEMERIKSAAN DATA</b>",
    paste0("<h1>", heading, "</h1><section>"), card(nrow(x), "Baris"),
    card(ncol(x), "Kolom"), card(sum(missing), "Sel NA"), card(nrow(issues), "Temuan"),
    "</section><h2>Kelengkapan kolom</h2>",
    "<article><table><thead><tr><th>Kolom</th><th>Tipe</th><th>NA</th><th>Persentase NA</th><th>Ditandai</th></tr></thead><tbody>",
    rows, "</tbody></table></article>",
    if (is.null(cols)) "<p>Pencilan belum diperiksa.</p>" else
      paste0("<p>Pemeriksaan ", toupper(method), ". Tanda - berarti kolom tidak dipilih. ",
             "Pencilan dan nilai nonfinit ditandai. Status sel: ", tally(flags$status), "</p>"),
    locations,
    if (panel_log_matches(x)) paste0("<p>Panel: ", tally(bps_log(x)$cells$status), "</p>"),
    "<h2>Validasi</h2>",
    if (length(key)) paste0("<p>Kunci: ", paste(html_escape(key), collapse = ", "), "</p>") else
      "<p>Keunikan kunci belum diperiksa.</p>",
    if (!nrow(issues)) "<p>Tidak ada temuan dari pemeriksaan yang dijalankan.</p>" else
      paste0("<p>", tally(issues$issue), "</p><p>Menampilkan ", nrow(show), " dari ",
             nrow(issues), " temuan. Masalah konversi memakai posisi sumber. ",
             "Pemeriksaan lain memakai posisi hasil.</p>"),
    if (nrow(show)) c("<article><table><thead><tr><th>Baris</th><th>Kolom</th><th>Temuan</th></tr></thead><tbody>",
                      details, "</tbody></table></article>"),
    "</main></html>")
  con <- file(path, open = "wx", encoding = "UTF-8")
  on.exit(close(con))
  writeLines(doc, con)
  invisible(path)
}

panel_log_matches <- function(x) {
  log <- bps_log(x)
  cells <- log$cells
  if (is.null(cells)) return(FALSE)
  measures <- unique(cells$indicator)
  identical(names(x), c(log$key, measures)) &&
    nrow(cells) == nrow(x) * length(measures) &&
    identical(unlist(lapply(x[measures], is.na), use.names = FALSE),
              cells$status != "observed")
}
