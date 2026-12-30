# bpsclean

[English](https://github.com/Ahyr17/bpsclean#readme)

Paket R untuk membaca tabel Excel dan PDF statistik Indonesia, memeriksa format angka, dan menelusuri perubahan sampai ke baris sumber. Proyek independen, tanpa afiliasi resmi dengan BPS.

## Menggabungkan indikator dan tahun

`bps_panel()` menyusun satu baris per kombinasi wilayah dan tahun yang muncul di data. Untuk tabel lebar, gunakan `bps_long()` terlebih dahulu.

```r
library(bpsclean)
d <- data.frame(kode = c("01", "02"), APS_2024 = c(81, 80),
                APS_2025 = c(82, 83), RLS_2024 = c(9, 10))
panel <- bps_panel(bps_long(d), id = "kode")
panel
subset(bps_log(panel)$cells, status != "observed")
```

Jika setiap indikator ada di tabel terpisah, beri nama pada elemen daftar. Urutan baris boleh berbeda. Untuk menumpuk beberapa tahun dengan kolom `indicator` yang sudah terisi, gunakan daftar tanpa nama.

```r
aps <- data.frame(kode = c("01", "02"), year = 2024, value = c(81, 80), unit = "%")
rls <- data.frame(kode = c("02", "01"), year = 2024, value = c(10, 9), unit = "tahun")
p <- bps_panel(list(APS = aps, RLS = rls), id = "kode", strict = TRUE)
bps_log(p)$units
```

- `missing` berarti baris sumber ada tetapi nilainya NA. `absent` berarti indikator tidak memiliki baris untuk kunci itu. Keduanya tampil sebagai NA. Gunakan `strict = TRUE` untuk menolak keduanya.
- `input` dan `input_row` menunjuk tabel dan posisi baris masukan. Periksa log sebelum mengurutkan atau memfilter hasil.
- Sertakan semua dimensi yang relevan di `id`, misalnya `c("kode", "jenis_kelamin")`. Duplikat kunci untuk satu indikator atau label satuan berbeda pada indikator yang sama menghentikan proses.
- Pastikan sendiri kesetaraan wilayah dan satuan antartahun. Kode teks "01" dan "1" berbeda. Fungsi ini tidak mengunduh data, menyelaraskan pemekaran, atau membuat kombinasi wilayah dan tahun yang sama sekali tidak muncul.

## Baca, bersihkan, dan periksa satu tabel

```r
library(bpsclean)
f <- system.file("extdata", "example.xlsx", package = "bpsclean")
hasil <- bps_auto(f, key = "Kabupaten/Kota")
bps_summary(hasil)
bps_log(hasil)$issues
bps_log(hasil)$changes
```

Untuk workbook dengan beberapa sheet, pilih satu lewat `sheet = "Nama sheet"`. Gunakan `read_bps_sheets(f, clean = TRUE)` untuk membaca semua sheet secara terpisah. Untuk PDF, pilih baris dari pratinjau terlebih dahulu.

```r
d <- data.frame(ref = c("01", "02"), nilai = c("1.234", "..."))
hasil <- bps_auto(d, key = "ref", decimal = ",", strict = TRUE)

pdf <- system.file("extdata", "example.pdf", package = "bpsclean")
if (requireNamespace("pdftools", quietly = TRUE)) {
  tabel <- bps_auto(pdf, page = 2, start = 2, end = 3, header = 1)
}
```

Secara default angka ambigu seperti `1.234` tetap berupa teks dan memicu peringatan. Gunakan `decimal = ","` jika titik adalah pemisah ribuan. Kolom kunci teks dilewati saat konversi angka otomatis. Nama wilayah masih dapat dirapikan. Untuk menjaga ejaan asli, gunakan `region_cols = character()`.

Periksa `bps_log(hasil)$issues` sebelum memfilter. Masalah pembacaan angka merujuk ke posisi sumber, sedangkan duplikat dan kunci kosong merujuk ke posisi hasil. Opsi `strict = TRUE` menghentikan proses jika validasi menemukan masalah. Tidak ada penghapusan duplikat atau pengisian nilai hilang otomatis. Untuk data API, periksa juga `attr(hasil, "audit")`.

## Membaca satu tabel PDF

Pasang `install.packages("pdftools")` sekali untuk fitur PDF. Contoh berikut memakai data simulasi bawaan paket.

```r
library(bpsclean)
f <- system.file("extdata", "example.pdf", package = "bpsclean")
baris <- bps_pdf_lines(f, page = 2)
cat(sprintf("%3s | %s\n", names(baris), baris), sep = "")

x <- read_bps_pdf(f, page = 2, start = 2, end = 3, header = 1)
bps_log(x)$breaks
hasil <- bps_clean(x, decimal = ",")
bps_log(hasil)$changes
```

Pilih nomor baris dari pratinjau tiap halaman. Hitung baris kosong juga. Batasi `start` dan `end` pada isi tabel agar judul, sumber, dan nomor halaman tidak ikut terbaca. Gunakan `header = c(1, 2)` untuk dua tingkat judul atau `header = integer(0)` jika tidak ada judul kolom.

Pemisah otomatis memakai celah minimal dua spasi yang sejajar di semua baris terpilih. Periksa nama kolom dan posisi angka terhadap PDF asli sebelum membersihkan. Jika perlu, tentukan `breaks = c(16, 26)` untuk memotong setelah karakter ke-16 dan ke-26, termasuk spasi awal tetapi tanpa nomor pratinjau. Sel kosong menjadi `NA`. Simbol seperti `...` tetap berupa teks sampai dibersihkan. Gunakan `bps_log(x)$page`, `$rows`, dan `$source_lines` untuk menelusuri sumber.

Baca satu tabel per halaman. Tabel harus berbasis teks dengan satu baris per observasi. Label terbungkus, sel gabungan, watermark, dan angka yang tidak sejajar dapat menggeser kolom. PDF hasil pindai perlu OCR lebih dahulu.

## Mengambil tabel dinamis dari Web API BPS

Daftarkan akses melalui [portal BPS](https://webapi.bps.go.id/developer/). Simpan kunci sebagai variabel lingkungan `BPS_API_KEY` di luar repositori, misalnya pada `~/.Renviron` milik pengguna. Mulai ulang R setelah mengubah berkas itu. Jangan membagikan isi kunci atau URL permintaan lengkap. Hindari log HTTP terperinci karena BPS menempatkan kunci pada URL.

```r
library(bpsclean)
stopifnot(nzchar(trimws(Sys.getenv("BPS_API_KEY"))))
bps_domains("prov")
bps_variables("0000", page = 1)
pilihan <- bps_search("kemiskinan")
pilihan[, c("var_id", "title")]
bps_periods(182)
hasil <- bps_download(var = 182, year = 2025)
head(hasil[, c("vertical", "period", "subperiod", "value", "unit")])

# Jika sudah tahu ID periode BPS
periode <- bps_periods(39, domain = "2100")
th <- periode$th_id[periode$period == "2024"]
x <- bps_api_data(var = 39, domain = "2100", th = th)
y <- bps_decode(x)
head(x)
audit <- attr(x, "audit")
table(audit$status)
subset(audit, status != "ok")
names(attr(x, "metadata"))
```

### Mengunduh beberapa indikator dan tahun

Cari ID melalui `bps_search()` lalu tentukan satu domain untuk seluruh permintaan. Contoh ini memakai dua indikator nasional dengan dimensi yang berbeda.

```r
batch <- bps_download_many(
  vars = c(70, 182), years = 2022:2023,
  domain = "0000", on_error = "warn"
)
batch$report
head(batch$data)
batch$metadata[["70_2023"]]
if (!is.null(batch$data)) {
  audit <- attr(batch$data, "audit")
  subset(audit, status != "ok")
}
```

Fungsi membaca katalog periode sekali per indikator lalu mengunduh tiap pasangan secara berurutan. Secara default proses berhenti saat ada kegagalan. Dengan `on_error = "warn"`, periksa `batch$report` sebelum menganalisis hasil. Jika semua permintaan gagal, `batch$data` bernilai NULL.

| Status | Arti |
|---|---|
| ok | Tabel berhasil dibaca. Lihat kolom non_ok untuk jumlah sel yang perlu diperiksa. |
| unavailable | Tidak ada periode yang cocok dengan tahun. |
| ambiguous | Lebih dari satu periode cocok dengan tahun. |
| catalog_error | Katalog periode gagal dibaca. |
| data_error | Unduhan, penguraian, atau verifikasi tabel gagal. |
| skipped | Permintaan tersisa dihentikan setelah HTTP 401, 403, atau 429. |

Gunakan pasangan `request_id` dan `cell_code` untuk menelusuri sel ke audit. Hasil berbentuk tabel panjang. Periksa arti dimensi, cakupan wilayah, subperiode, dan satuan sebelum menyusun panel. Contoh berikut hanya mengambil indikator 70 dari hasil di atas.

```r
if (any(batch$report$var_id == "70" & batch$report$status == "ok")) {
  d <- subset(batch$data, var_id == "70")
  p <- bps_panel(d, id = c("vertical_id", "breakdown_id", "subperiod_id"),
                 year = "period", indicator = "var_id")
}
```

### Memilih satu indikator

Unduh langsung dengan `bps_download(keyword = "Garis Kemiskinan (Rupiah/Kapita/Bulan) Menurut Daerah", year = 2025)` jika pencarian menghasilkan satu indikator. Jika metadata satuan kosong, `unit` tetap `NA` meski judul memuat satuan. Jika pencarian seperti `bps_search("kemiskinan")` memberi beberapa hasil, pilih `var` dari kolom `var_id`. Tahun harus cocok persis dengan satu label periode. Pencarian membaca semua halaman secara default dengan batas 20 halaman. Persempit kata kunci atau naikkan `max_pages` jika perlu. Daftar domain layanan bisa berbeda dari 38 provinsi di `bps_regions()`.

`bps_decode(x)` menguraikan sel yang tersedia tanpa mengisi kombinasi kosong. Kolom `vertical` bisa berisi kategori selain wilayah. Untuk memeriksa kode yang gagal, gunakan `bps_decode(x, strict = FALSE)`. Dimensi yang tidak dapat dipastikan menjadi NA dan `decode_status` mencatat `unmatched` atau `ambiguous`. Kolom `value_status` mencatat hasil pembacaan angka secara terpisah.

Lihat [panduan Web API BPS](https://webapi.bps.go.id/documentation/). Gunakan ID variabel dan periode yang tersedia untuk domain tujuan. `th` adalah ID periode BPS. Jika `th = NULL`, segmen periode tidak dikirim dan ketersediaan data bergantung pada tabel. Tulis domain empat digit sebagai teks.

Hasil mentah `bps_api_data()` selalu memiliki dua kolom. `cell_code` mempertahankan kode sel gabungan sebagai teks, termasuk nol di depan. Kode ini belum diuraikan menjadi dimensi wilayah, periode, dan indikator. Jangan langsung memasukkannya ke `bps_convert_code()`. Kolom `value` bertipe double. Atribut `metadata` menyimpan bagian lain respons selain `datacontent`.

| Status audit | Arti |
|---|---|
| ok | Angka hingga, termasuk nol, desimal bertitik dan notasi ilmiah |
| marker | Teks kosong, tanda minus tunggal atau tiga titik |
| missing | JSON null |
| ambiguous | Pemisah berupa koma, spasi atau format angka campuran |
| precision_loss | Nilai absolut minimal 2^53 atau teks angka bukan nol yang terbaca sebagai nol |
| invalid | Nilai tidak didukung, misalnya boolean atau angka di luar rentang |

Selain `ok`, hasil numerik menjadi NA. `value_raw` adalah representasi teks sesudah JSON dibaca, sehingga bentuk penulisan asli angka JSON bisa berubah. Ambil atribut audit sebelum menyaring atau mengurutkan hasil. Cocokkan lewat `cell_code` bila urutan baris sudah berubah. Untuk mempertahankan atribut saat menyimpan gunakan `saveRDS()`.

Tes rutin menggunakan respons simulasi. Untuk memeriksa koneksi secara terpisah, jalankan `source("tools/check-bps-live.R")` di folder proyek dengan kunci aktif. Skrip memeriksa struktur dan menghitung status tanpa mencetak URL. Bandingkan nilai yang akan dipakai untuk analisis dengan tabel sumber BPS pada periode dan wilayah yang sama.

## Kode wilayah dan pencocokan nama

```r
library(bpsclean)
bps_convert_code(c("2101", "2102", "2171"))
bps_convert_code(c("21.02", "21.01"), from = "kemendagri")
bps_match_region(c("Kab. Karimun", "Batm", "Tanjungpinang"), province = "21")
bps_match_region(c("Bogor", "Kota Bogor", "Kabupaten Bogor"))
bps_match_region("Kep. Riau", level = "province")
```

Kode BPS Karimun 2101 berpasangan dengan 21.02, sedangkan Bintan 2102 dengan 21.01. Masukkan kode sebagai teks supaya nol akhir seperti pada "11.10" tetap utuh. Satu baris keluaran mewakili satu masukan, termasuk bila ada duplikat. Periksa `status` sebelum menggabungkan data.

| Hasil pencocokan nama | Arti |
|---|---|
| exact | Ada satu kecocokan setelah penyeragaman huruf, spasi dan tanda baca. |
| review | Ada satu saran untuk diperiksa. Kode tetap kosong. |
| ambiguous | Ada beberapa calon dengan jarak sama. Tentukan jenis wilayah atau provinsi. |
| unmatched | Tidak ada calon yang memenuhi batas jarak. |
| unknown_province | Provinsi tidak ditemukan dalam referensi. |
| missing | Masukan kosong. |

Gunakan `max_distance = 0` untuk menonaktifkan saran. Filter `province` menerima nama lengkap atau kode BPS provinsi. Contoh "Batm" bisa mengarah ke Batam atau Batu. Setelah verifikasi, jalankan ulang dengan nama yang benar. Nama daerah tidak diganti otomatis.

### Cakupan dan asal referensi

Referensi historis memadankan lampiran [Peraturan BPS Nomor 5 Tahun 2021](https://ppid.bps.go.id/upload/doc/Peraturan_Badan_Pusat_Statistik_Nomor_5_Tahun_2021_tentang_Kode_dan_Nama_Wilayah_Kerja_Statistik_1658133101.pdf) (semester I) dengan [Permendagri Nomor 72 Tahun 2019](https://balaipemdesdilampung.kemendagri.go.id/assets/files/PERMENDAGRI-NO-72-TAHUN-2019.pdf). Nama mengikuti BPS. Kedua sumber berbeda tahun sehingga tabel ini tidak menyatakan bahwa seluruh kode berlaku serentak. Skrip penyusunan tersedia di `tools/build-regions.py`. Nama lama Toba Samosir dan Mahakam Hulu tetap dapat dicari.

- `bps_regions()` menyediakan 38 pasangan kode provinsi berdasarkan [BPS SIRUSA, variabel 225782](https://sirusa.bps.go.id/metadata/variabel/b3cc6636-8cf9-9c1c-6be4-d37e22fc02f0) dan [BPSDM Kemendagri, laporan 297, halaman PDF 53](https://bpsdm.kemendagri.go.id/getdownloadlaporan/297#page=53). Keduanya diakses pada 26 Desember 2026. Nama mengikuti BPS, termasuk Kepulauan Bangka Belitung yang ditulis Bangka Belitung pada daftar Kemendagri. Data ada di `inst/extdata/provinces38.csv`.
- Referensi standar mencakup 472 pasangan kabupaten/kota di luar Papua dari tabel historis. Tahun berlaku masing-masing belum diverifikasi ulang. Seluruh kode kabupaten/kota di enam provinsi Papua dikecualikan dari mode standar. Kode yang tidak ditemukan menghasilkan `unmatched`.
- `bps_regions(historical = TRUE)` membaca berkas terpisah `inst/extdata/regions34.csv` yang memuat 34 provinsi dan 514 kabupaten/kota lama. Contoh penggunaannya adalah `bps_convert_code("9401", ref = bps_regions(TRUE))`. Pilih referensi berdasarkan cakupan publikasi. Tahun observasi saja tidak menentukan batas wilayah yang dipakai.
- Untuk mengganti referensi, masukkan `ref` berupa data frame berisi kolom karakter `bps`, `kemendagri`, `name`, `type`, `province`. Gunakan nama dasar tanpa awalan, jenis `province`, `kabupaten` atau `kota`, dan kode provinsi BPS dua digit. Kode kabupaten/kota memakai format 2101 dan 21.02. Kode sumber yang memiliki lebih dari satu pasangan ditandai ambiguous. Kecamatan dan desa belum didukung.

## Pemekaran provinsi Papua tahun 2022

```r
bps_split(c("94", "95", "92", "21"))
bps_split(c("9401", "9107", "9171"), historical = TRUE)
bps_split("91.01", from = "kemendagri", historical = TRUE)
```

Masukkan kode, bukan nama. Tentukan sistem kode secara eksplisit bila menggunakan Kemendagri. Misalnya 94 berarti Papua pada BPS dan Papua Tengah pada Kemendagri. Kolom keluaran `old_province`, `new_province`, dan `successors` selalu memakai kode BPS.

| Induk BPS | Provinsi baru | BPS | Kemendagri | Kab/kota beralih | Sumber |
|---|---|---|---|---:|---|
| 94 Papua | Papua Selatan | 95 | 93 | 4 | [UU 14/2022](https://peraturan.bpk.go.id/Details/217796/uu-no-14-tahun-2022) |
| 94 Papua | Papua Tengah | 96 | 94 | 8 | [UU 15/2022](https://peraturan.bpk.go.id/Details/217798/uu-no-15-tahun-2022) |
| 94 Papua | Papua Pegunungan | 97 | 95 | 8 | [UU 16/2022](https://peraturan.bpk.go.id/Details/217799/uu-no-16-tahun-2022) |
| 91 Papua Barat | Papua Barat Daya | 92 | 96 | 6 | [UU 29/2022](https://peraturan.bpk.go.id/Details/232726/uu-no-29-tahun-2022) |

Daftar kabupaten/kota pada tiap UU dipadankan menurut nama dan jenis wilayah dengan kode BPS semester I 2021. Hasilnya tersimpan dalam `splits2022.csv`. Fungsi mengidentifikasi provinsi induk (`parent`), provinsi baru (`new_province`), serta kabupaten/kota historis yang berpindah (`moved_district`) atau tetap (`retained_district`). Untuk induk, `successors` memuat induk setelah pemekaran dan seluruh anak. `new_province` dibiarkan NA karena tidak ada satu tujuan tunggal. Jangan membagi nilai indikator lama secara otomatis ke seluruh penerus. Status `outside_scope` berarti wilayah tidak diperiksa dalam empat peristiwa ini.

## Memeriksa satuan statistik

```r
hasil <- bps_check_units(
  c("PDRB (Ribu Rp)", "Rp/kapita/bulan", "APS (%)", "Kunjungan", "Tidak diketahui"),
  c("Rp", "Rp/kapita/tahun", "persen", "orang", "Rp")
)
hasil[, c("label", "expected", "status")]
```

Berikan daftar satuan pembanding sesuai metadata publikasi. Satu pembanding dapat dipakai untuk semua label. Untuk data frame, hanya nama kolom yang dibaca. Gunakan pembanding bernama sesuai seluruh nama kolom atau pilih kolom ukuran terlebih dahulu.

| Status | Makna |
|---|---|
| ok | Satuan, skala dan penyebut yang tertulis cocok. |
| scale_mismatch | Skala berbeda, misalnya ribu Rp dan Rp. |
| basis_mismatch | Penyebut berbeda, misalnya per kapita per bulan dan per kapita per tahun. |
| unit_mismatch | Satuan dasar berbeda, misalnya persen dan proporsi, atau kg dan ton. |
| missing | Label kosong. |
| unknown / unknown_expected | Satuan masukan atau pembanding tidak dikenali. |

Fungsi memeriksa teks satuan langsung atau satu keterangan dalam tanda kurung atau kurung siku. Tersedia rupiah, orang/jiwa, rumah tangga, kunjungan, persen, poin persentase, proporsi, indeks, unit, waktu, berat, panjang, luas, dan liter. Skala mencakup ribu, juta, miliar, dan triliun. Penyebut eksplisit mencakup kapita, rumah tangga, hari, bulan, tahun, km2, dan ha. Jika penyebut hanya tersirat dalam nama indikator, masukkan satuan lengkap secara eksplisit. Fungsi tidak mengonversi angka, menebak satuan dari besar nilai, atau memeriksa tahun dasar harga. Utamakan perbedaan satuan, lalu penyebut, lalu skala. Detail ketiganya tersedia di keluaran.

## Coba dalam satu menit

Di folder proyek, jalankan `devtools::load_all()`. Jika paket sudah terpasang, gunakan `library(bpsclean)`. Contoh berikut memakai data simulasi yang disertakan.

```r
f <- system.file("extdata", "example.xlsx", package = "bpsclean")
raw <- read_bps(f)
d <- bps_clean(raw)
d
bps_validate(d, key = "Kabupaten/Kota")
bps_log(d)$changes
bps_log(d)$notes
```

Kolom pertama berisi Kabupaten Karimun dan Kota Batam. Nilai tahun 2024 menjadi 1234.5 dan 1234.567. Tanda minus tunggal di tahun 2025 menjadi NA dan tetap tercatat di log.

## Format panjang dan pemeriksaan total

```r
# Gunakan tabel contoh d dari bagian sebelumnya.
panjang <- bps_long(d)
panjang[, c("Kabupaten/Kota", "indicator", "year", "value")]

# Contoh simulasi konsumsi dalam rupiah
belanja <- data.frame(
  Wilayah = c("A", "B", "C", "D"),
  Total = c(100, 101, 97, 100),
  Nasi = c(60, 60, 60, NA),
  Teh = c(40, 40, 40, 40)
)
cek <- bps_check_total(belanja, "Total", c("Nasi", "Teh"),
                       tolerance = 1, id = "Wilayah")
cek[, c("Wilayah", "difference", "status")]
```

| Wilayah | Total dikurangi jumlah rincian | Status |
|---|---:|---|
| A | 0 | ok |
| B | 1 | within_tolerance |
| C | -3 | mismatch |
| D | NA | incomplete |

Gunakan rincian yang saling lepas, mencakup seluruh komponen, dan memiliki satuan sama. Toleransi bawaan nol. Selisih yang masih dalam toleransi belum membuktikan penyebabnya pembulatan. Jika nilai hilang, fungsi tidak mengisi nol. Nilai tak hingga atau NaN memicu status `nonfinite`.

Fungsi `bps_long()` memilih kolom dengan satu tahun pada label. Gunakan `cols = c("Nasi", "Teh")` untuk memilih sendiri kolom tanpa tahun. Kolom lainnya dipertahankan sebagai identitas. Periksa log sebelum mengubah bentuk tabel. Kolom `.row` dan `.column` merujuk ke posisi baris dan nama kolom pada tabel masukan.

Jika ada kolom yang seluruhnya berisi tanda seperti `-`, periksa catatan BPS lebih dulu. Setelah memastikan tanda tersebut berarti data kosong, pilih kolom secara eksplisit. Contoh untuk tabel dengan satu kolom wilayah di awal dan sisanya ukuran per tahun:

```r
raw <- read_bps("gini.xlsx")
d <- bps_clean(raw, numeric_cols = names(raw)[-1])
panjang <- bps_long(d)
```

## Ringkasan dan banyak sheet

```r
bps_summary(d)
tabs <- read_bps_sheets(f, clean = TRUE)
lapply(tabs, bps_summary)
```

Setiap kolom mendapat satu baris ringkasan. Misalnya 4 nilai kosong dari 38 provinsi menghasilkan 10,53% pada kolom PDRB. Kolom `markers` menghitung simbol yang diubah menjadi NA, sedangkan `missing` juga mencakup NA yang sudah ada. Kolom `numbers` menghitung tindakan number di log. Periksa sel bertanda `review` di `bps_log(d)$changes`. Jalankan ringkasan sebelum mengubah tabel.

```r
# Untuk workbook dengan lembar data dan lembar catatan
tabs <- read_bps_sheets("tabel.xlsx", clean = TRUE, on_error = "warn")
names(tabs)
attr(tabs, "errors")
lapply(tabs, bps_validate)
```

Hasil berupa daftar tabel sesuai nama sheet. Secara bawaan kegagalan satu sheet menghentikan proses. Mode `warn` mempertahankan sheet yang berhasil dan melaporkan kegagalan. Gunakan `sheets = c(1, 3)` untuk memilih lembar tertentu. Untuk tata letak yang berbeda, gunakan `read_bps()` per lembar dengan batas masing-masing.

## Memilih format angka

| Masukan teks | Pilihan | Hasil |
|---|---|---|
| `1.234,56` | `decimal = ","` | 1234.56 |
| `0.329` | `decimal = "auto"` | 0.329 |
| `74.982 (**)` | `decimal = "auto"` | Kolom tetap berupa teks, ditandai untuk diperiksa |
| `74.982 (**)` | `decimal = ","` | 74982 |
| `74.982 (**)` | `decimal = "."` | 74.982 |

Periksa satuan dan catatan tabel sebelum memilih pemisah desimal. `bps_clean()` memakai mode otomatis. Fungsi langsung `bps_number()` memakai koma secara bawaan untuk kompatibilitas. Pada mode otomatis, fungsi langsung memberi peringatan dan NA untuk angka ambigu. Gunakan `strict = TRUE` untuk menghentikan proses jika formatnya meragukan.

```r
bps_number(c("1.234,56", "2.500"))
bps_missing(c("0", "-", "..."), markers = "...")
bps_year(c("2024**", "2020-2025"))
bps_region(c("Kab. Karimun", "KOTA BATAM"))
```

## Tabel sendiri

```r
raw <- read_bps("tabel.xlsx", sheet = 1)
names(raw)
bps_log(raw)$header
bps_log(raw)$bounds
hasil <- bps_clean(raw)
bps_validate(hasil)
saveRDS(hasil, "hasil.rds")
```

Jika deteksi keliru, tentukan posisi secara manual. Nomor dihitung dari awal persegi panjang yang dibaca. Gunakan range eksplisit bila ada beberapa tabel. Baris kosong di luar tabel dapat dilewati oleh readxl.

```r
raw <- read_bps("tabel.xlsx", range = "A1:C42",
                header = 2:3, start = 4, end = 41)
hasil <- bps_clean(raw, decimal = ",", numeric_cols = names(raw)[2:3])
```

- `bps_detect()`, `bps_header()`, dan `bps_footnote()` juga dapat digunakan pada matriks mentah. Header bertingkat diisi ke kanan mulai dari kolom ukuran kedua. Label header asli tersimpan dalam log.
- `bps_combine("folder_data")` membaca lembar pertama dari setiap XLS atau XLSX. Nama, urutan, dan tipe kolom harus cocok. Kolom `.source` menunjukkan nama file. Gunakan `bps_log(hasil)$files` untuk log per file.
- Validasi menandai duplikat, kunci kosong, kolom kosong, nilai tak hingga dan kegagalan parsing. Pemeriksaan ini tidak membuktikan kebenaran statistik atau kesesuaian satuan.
- Tanda khusus memiliki arti yang bergantung pada publikasi. Simbol tidak diasumsikan nol. Kolom yang hanya terdiri dari simbol dipertahankan sampai dipilih secara eksplisit. Nama wilayah hanya dirapikan pada awalan dan spasi.
- Tinjau log segera setelah pembersihan. Jika ingin mengganti pengaturan, ulangi dari `raw`. CSV tidak menyimpan atribut log. Lindungi file RDS karena memuat data asal.
- Angka Excel yang sudah numerik dipertahankan. Format tampilan Excel seperti nol awal pada kode numerik tidak dapat dipulihkan otomatis. Tentukan kolom ukuran secara eksplisit jika terdapat identitas numerik.

## Pengembangan

```r
devtools::document()
devtools::test()
devtools::check()
```

Laporkan kasus dengan contoh kecil yang sudah dianonimkan dan hasil yang diharapkan di [Issues](https://github.com/Ahyr17/bpsclean/issues).

## Referensi untuk pengujian lanjutan

Tautan berikut mengarah ke tabel publik. Berkas asli tidak dibundel. Saat menguji unduhan baru, periksa baris pertama dan terakhir, satuan, simbol, dan total terhadap sumber.

- [Pengeluaran per kapita](https://www.bps.go.id/id/statistics-table/3/VTJaSFFtWklXVnBYZVdSREwyczJlbm93UWpVM1FUMDkjMyMwMDAw/rata-rata-pengeluaran-per-kapita-sebulan-menurut-kelompok-komoditas-dan-klasifikasi-desa-rupiah-.html)
- [Angka partisipasi sekolah](https://www.bps.go.id/id/statistics-table/2/MjIxMSMy/angka-partisipasi-sekolah)
- [Wisatawan mancanegara Kepri](https://kepri.bps.go.id/id/statistics-table/2/NTEwIzI%3D/number-of-tourists-by-nationality.html)
- [Kemiskinan](https://www.bps.go.id/id/statistics-table/2/MTg1IzI%3D/jumlah-penduduk-miskin-ribu-jiwa-menurut-provinsi-dan-daerah.html)
- [Pertumbuhan penduduk](https://www.bps.go.id/id/statistics-table/2/MTk3NiMy/laju-pertumbuhan-penduduk-menurut-provinsi.html)
- [PDRB per kapita](https://www.bps.go.id/id/statistics-table/3/YWtoQlRVZzNiMU5qU1VOSlRFeFZiRTR4VDJOTVVUMDkjMw%3D%3D/per-capita-gross-regional-domestic-product-at-current-market-prices-by-province--thousand-rupiahs---2024.html)

## Memeriksa pencilan

```r
d <- data.frame(tahun = rep(2024, 6), APS = c(72, 74, 75, 76, 97, 103))
cek <- bps_outliers(d, "APS", by = "tahun", limits = c(0, 100))
subset(cek, flag)
```

Gunakan `method = "mad"` untuk pendekatan median. Pencilan statistik perlu ditinjau. Nilai di luar batas substantif ditandai tersendiri. Kelompok kecil dan kelompok tanpa variasi yang memadai diberi status `insufficient` atau `zero_spread`. Data asli tidak diubah.

## Menyamakan batas provinsi sebelum dan sesudah pemekaran Papua

```r
d <- data.frame(kode = c("91", "91", "92"), tahun = c(2020, 2024, 2024),
                persen = c(20, 10, 30), penduduk = c(400, 100, 300))
geo <- c("historical34", "current38", "current38")
h <- bps_harmonize(d, "kode", "persen", geo, "weighted_mean",
                   by = "tahun", weight = "penduduk")
bps_log(h)$mapping
```

Tentukan cakupan dari metadata publikasi. Tahun saja tidak menentukan batas wilayah. Contoh simulasi menghasilkan 20 dan 25 persen pada batas lama. Gunakan bobot penyebut yang sesuai dan hanya gunakan `sum` untuk angka yang dapat dijumlahkan. Jangan merata-ratakan indeks komposit seperti IPM. Untuk setiap kelompok, kode BPS 91 dan 92 bergabung ke 91, sedangkan 94, 95, 96 dan 97 ke 94. Semua komponen kelompok terdampak harus ada. Nilai NA tetap membuat agregat NA. Fungsi tidak membagi angka historis ke wilayah baru atau menebak kode kabupaten.

## Laporan kualitas data HTML

```r
d <- data.frame(kode = c("01", "02", "03", "04", "05"), APS = c(78, 80, 82, 98, NA))
f <- tempfile(fileext = ".html")
bps_report(d, f, key = "kode", cols = "APS", title = "Pemeriksaan APS")
browseURL(f)
```

Laporan dapat dibuka tanpa internet. Jumlah temuan validasi terpisah dari penanda pencilan. Persentase kosong menghitung NA termasuk NaN. Jalankan sebelum memfilter hasil yang memiliki log. Gunakan nama berkas baru karena laporan lama tidak ditimpa.

## Ekspor Excel, SPSS, dan Stata

Pasang dependensi opsional sekali dengan `install.packages(c("writexl", "haven"))`.

```r
d <- data.frame(kode = c("01", "02"), "RLS (tahun)" = c(8.2, NA), check.names = FALSE)
bps_export(d, "hasil.xlsx")
nama_spss <- bps_export(d, "hasil.sav")
nama_stata <- bps_export(d, "hasil.dta")
nama_stata
```

Setiap berkas dibaca kembali sebelum disalin ke tujuan baru. Excel mempertahankan nama kolom. SPSS dan Stata memakai nama portabel hingga 32 karakter. Simpan tabel pemetaan nama. Kode sebaiknya bertipe teks. Faktor menjadi label teks dan logika menjadi 0/1. Pada kolom teks, SPSS dan Stata memakai string kosong untuk NA, sedangkan Excel memakai NA untuk string kosong. Konversi ini memicu peringatan. Kolom tanggal dan kelas khusus perlu dikonversi secara eksplisit. Hanya kolom data yang diekspor. Log, atribut, dan nama baris tidak disertakan.
