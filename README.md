# bpsclean

Paket R untuk membaca tabel Excel statistik Indonesia, memeriksa format angka, dan menelusuri perubahan sampai ke baris sumber. Proyek independen, tanpa afiliasi resmi dengan BPS.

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
