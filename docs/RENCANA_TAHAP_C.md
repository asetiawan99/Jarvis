# Rencana Tahap C — Impor multiformat

Status: **C-1 (XLSX, CSV, ICS) selesai 28 November 2026** (PR #3). **C-2 (PDF teks, PDF scan, foto/OCR) dikerjakan 29 November 2026**; ceklis uji: [CEKLIS_UJI_TAHAP_C2.md](CEKLIS_UJI_TAHAP_C2.md). Sesuai keputusan pengguna (29 Nov 2026), APK uji HP baru dibuat **setelah Tahap D**.

Lingkup (PRD §3, §13, §14): XLSX, CSV, ICS, PDF teks, PDF scan, JPG/JPEG/PNG; pemeriksaan, duplikat, pembaruan, dan pembatalan kelompok.

## Keputusan pengguna (28 November 2026)

- PR #1 (Tahap A) dan PR #2 (Tahap B) di-merge ke `main` atas permintaan pengguna. Tahap C dibuat dari `main`.
- Tahap C dibagi dua dengan jeda uji: **C-1** (fondasi, XLSX, CSV, ICS, pemetaan shift, duplikat, pembaruan) lalu **C-2** (PDF dan foto).
- OCR di C-2: Google ML Kit (lokal di HP) bila lolos pengecekan privasi; bila ternyata mengirim data penggunaan yang tidak bisa dimatikan, beralih ke Tesseract dan dilaporkan.
- File contoh pribadi menyusul. Bila nanti diberikan (`E:\Project\Jarvis\sampel-pribadi\`), file asli tidak di-commit; test memakai salinan yang disamarkan.
- Widget layar utama tetap ditunda (sesudah Tahap B; urutan dengan C diputuskan pengguna).
- 29 November 2026: pengguna menyetujui pengunduhan data bahasa Tesseract `ind` dan `eng` (tessdata_fast) untuk dibawa di dalam aplikasi.
- 29 November 2026: pengguna mengirim kalender pendidikan (PDF Canva, 24 halaman) dan meminta (1) aplikasi bisa membaca format kalender bulanan seperti itu, sebagai bagian C-2 sebelum push, dan (2) file jadwal siap-impor dari isinya plus template untuk jadwal berikutnya. File asli tidak di-commit; hasil konversinya disimpan di `E:\Project\Jarvis\sampel-pribadi\` (diabaikan git).
- 29 November 2026: **build APK untuk uji HP dilakukan setelah Tahap D saja.** C-2 diverifikasi dengan test dan emulator; uji Galaxy A26 untuk C-1, C-2, dan D dilakukan bersama setelah Tahap D.

## Task C-1

| # | Task | Hasil |
|---|---|---|
| C0 | Paket dan rencana | Bagian "Keputusan teknis" |
| C1 | Fondasi: skema DB v2 (catatan sumber, hash file, preset), migrasi v1→v2 diuji; pembacaan file di isolate dengan dialog Batal | `AgendaDatabase` v2, `ImportSession` |
| C2 | Pilih & cek file: pemilih file Android, batas 20 MB, format dari isi file; XLS lama, XLSM, terenkripsi, HEIC ditolak dengan saran; PDF/foto ditandai "C-2" | `checkImportFile` |
| C3 | XLSX: pembaca sendiri (nilai sel tersimpan, formula tidak dijalankan, tanggal dari format sel); pilih sheet; mode tabel dan roster mendatar (nama target wajib) | `XlsxReader`, `table_import`, `roster_import` |
| C4 | CSV: encoding (otomatis/UTF-8/UTF-16/Latin-1), pemisah (otomatis/koma/titik koma/tab/garis tegak); tanggal ambigu wajib dipilih urutannya; tanggal tanpa tahun wajib dipilih tahunnya | `CsvReader`, `date_text` |
| C5 | ICS: UID, TZID/UTC → zona perangkat (instant sama), RRULE yang didukung editor jadi rangkaian, sisanya (COUNT, BYDAY bernomor, EXDATE, RECURRENCE-ID) diuraikan dalam rentang 1 tahun dengan keterangan; dibatalkan & rusak ditandai | `ics`, `ics_import`, `ics_time` |
| C8 | Pemetaan kode shift oleh pengguna (arti, jam, seharian; shift malam berakhir esok); preset bisa disimpan/dipakai/dihapus; preset contoh S/M/OS/OFF/CUTI | Layar Periksa file |
| C9 | Pratinjau: filter Baru/Mungkin duplikat/Berubah/Tidak berubah/Bermasalah, alasan per baris, perbaiki baris lewat formulir, pengingat massal, batas 2.000 | Layar Pratinjau |
| C10 | File identik → "Abaikan / Periksa"; pembaruan kelompok menampilkan isi lama vs baru, yang hilang dari file, dan yang sudah diedit pengguna; mode "Tambah saja" / "Ganti yang belum selesai"; riwayat selesai tetap; simpan atomik | `classifyCandidates`, `commitImport` |
| C11 | Test per format dengan file contoh terkontrol (`tool/make_import_fixtures.py`), uji beban 2.000 kandidat, emulator | — |

## Keputusan teknis (C0)

| Paket | Versi | Lisensi | Peran |
|---|---|---|---|
| archive | ^4.0.7 | MIT | Membuka ZIP XLSX |
| xml | ^7.0.1 | MIT | Membaca XML XLSX |
| csv | ^8.0.0 | MIT | Mengurai CSV (kutip, pemisah) |
| rrule | ^0.2.18 | Apache-2.0 | Menguraikan RRULE ICS |

- **XLSX dibaca dengan pembaca sendiri**, bukan paket `excel`, karena pembaca sendiri mengambil **nilai tersimpan** sel berformula tanpa menjalankan formula, dan tidak membawa dependensi berat. Makro tidak dibaca.
- **Batas pengaman**: 5.000 baris × 400 kolom per sheet; 2.000 kandidat per sesi (sisanya diberi tahu, bukan dibuang diam-diam).
- **Identitas sumber** (`sourceKey`): ICS = UID (+ RECURRENCE-ID/instance); roster = sheet + nama + tanggal; tabel = sheet + nomor baris.
- **Duplikat**: judul ternormalisasi **dan** waktu sama dengan kegiatan aktif (judul saja tidak cukup). Tidak pernah digabung otomatis; default tidak dicentang.
- **Diedit pengguna**: revisi kegiatan > 1 atau ada perubahan "kemunculan ini". Kegiatan itu tidak diganti tanpa dicentang.
- **Hash file**: SHA-256 isi file disimpan per kelompok.
- **Preset roster** membawa arti kode, pengingat, dan urutan tanggal; struktur baris/kolom tetap dari sheet yang dibuka (tiap file berbeda).
- **Cadangan**: tabel `import_records` dan `import_presets` ikut dicadangkan; cadangan lama (tanpa tabel itu) tetap bisa dipulihkan.

## Hasil uji beban (laptop, test)

2.000 kandidat / 366 hari: baca 0,08 s, susun 0,17 s, simpan 1,4 s. Belum diukur di Galaxy A26.

## Keterbatasan C-1

- Tabel "satu kegiatan per baris" belum mendukung pemetaan kolom tanggal mulai/akhir terpisah untuk kegiatan multi-hari.
- ICS: VTIMEZONE kustom diabaikan; zona dibaca dari TZID memakai database tz (nama gaya Windows yang umum dipetakan). Waktu mengambang dibaca sebagai jam lokal perangkat.
- Rentang ICS dipilih dari tanggal mulai (1 tahun), belum bisa memilih tanggal akhir sendiri.
- Kode roster yang tidak dipetakan selalu bermasalah (tidak ada pilihan "abaikan kode ini" tersendiri; cukup tidak dipetakan).
- Belum diuji dengan file roster/jadwal asli pengguna.

## Task C-2

| # | Task | Hasil |
|---|---|---|
| C12 | Cek privasi OCR: ML Kit vs Tesseract | ML Kit tidak lolos, dipakai Tesseract (lihat di bawah) |
| C13 | PDF teks: baca teks + posisi huruf per halaman, susun ulang jadi tabel (baris dari posisi vertikal, kolom dari tepi kiri); satu bagian per halaman ("Hal 1") plus gabungan semua halaman teks ("Hal 1–3"); maks. 50 halaman; PDF berpassword ditolak dengan saran | `PdfrxReader`, `layoutToSheet`, `wordsFromChars` |
| C14 | PDF scan: halaman tanpa lapisan teks dikenali; tombol "Baca teks (OCR)" per halaman; halaman dirender lalu dibaca Tesseract | `ImportSession.ocrCurrentSheet` |
| C15 | Foto JPG/PNG: layar "Siapkan foto" (putar 90°, kotak potong dengan sudut yang bisa digeser), lalu diolah di isolate (orientasi EXIF, putar, potong, perkecil ≤2.400 px, abu-abu) dan dibaca OCR | `ImageAdjustScreen`, `prepareImageForOcr` |
| C16 | Hasil OCR wajib ditinjau: spanduk peringatan, setiap baris bertanda "Periksa dulu" dan **tidak tercentang otomatis**; diperbaiki lewat formulir → tanda hilang | `ImportCandidate.needsReview` |
| C17 | "Lihat sumber": gambar halaman/foto yang bisa diperbesar, dari layar Periksa dan Pratinjau | `SourceImageScreen` |
| C18 | Test (PDF/OCR palsu, tata letak, putar/potong) dan uji emulator dengan file contoh fiktif (`tool/make_pdf_image_fixtures.dart`) | — |
| C19 | **Kalender bulanan** (kalender pendidikan/dinding, PDF teks, PDF scan setelah OCR, atau foto): judul bulan + tahun, baris nama hari (Minggu/Senin di kolom pertama, nama panjang/pendek), angka tanggal → kotak per tanggal; teks di kotak = kegiatan seharian; tulisan yang melebar beberapa kotak = beberapa hari (dibuat per hari); jam di kotak ("08.00-10.00") dipakai; kotak bersama 23/30; daftar di samping ("1.SENIN 12 JAN", "6: Haflah", "10-11: …", "8 Nyepi") tidak dicentang otomatis; warna kotak dari gambar halaman: merah = "Kotak merah (biasanya libur)", rentang spanduk mengikuti kotak sewarna di sebelahnya. Mode **Kalender** dipilih otomatis; pilihan: Impor mulai (default hari ini), kategori, seharian atau jam mulai + pengingat | `readMonthCalendar`, `buildCalendarCandidates`, `cellColorsFromPng` |
| C20 | Pemecah kata PDF diperbaiki untuk huruf renggang (tracking) dan spasi buatan pembaca PDF ("EVE NT" → "EVENT") | `wordsFromChars` |
| C21 | Template jadwal siap-impor (`docs/template/template_jadwal.xlsx` dan `.csv`, dibuat `tool/make_template.py`), dijaga test agar selalu terbaca otomatis | `test/app/template_test.dart` |

## Keputusan teknis C-2

### OCR: ML Kit tidak lolos, dipakai Tesseract

Google ML Kit memang mengenali teks di perangkat, tetapi menurut ketentuan dan pengungkapan data Android-nya, ML Kit mengirim metrik penggunaan, info perangkat, dan ID per instalasi ke Google, dan tidak ada cara mematikannya. Ini bertentangan dengan PRD §16 (tanpa telemetri). Sesuai keputusan pengguna, dipakai **Tesseract** (sepenuhnya lokal, tanpa jaringan).

| Paket / data | Versi | Lisensi | Peran |
|---|---|---|---|
| pdfrx | 2.4.5 (dikunci) | MIT | Membaca teks dan posisi huruf PDF, merender halaman (PDFium, BSD/Apache-2.0) |
| tesseract_ocr | ^0.6.0 | BSD-3 (pembungkus) / Apache-2.0 (Tesseract4Android) | OCR lokal, keluaran hOCR (kata + kotak posisi) |
| tessdata_fast `ind`, `eng` | — | Apache-2.0 | Data bahasa, ±5,2 MB, dibawa di `assets/tessdata/` |
| image | ^4.13.1 | MIT | Putar, potong, perkecil, abu-abu, PNG |
| path_provider | ^2.1.6 | BSD-3 | Folder internal untuk data bahasa dan file sementara OCR |
| archive | ^4.5.0 (naik dari ^4.0.7) | MIT | Diwajibkan `image` |

- **pdfrx dikunci 2.4.5**: versi 3.x memakai build hook yang mengompilasi kode C di komputer build (butuh Visual Studio di Windows). 2.4.5 memakai PDFium siap pakai yang diunduh saat build, bukan saat aplikasi berjalan.
- **Tanpa izin internet di APK rilis.** Manifest debug memuat INTERNET hanya karena Flutter menambahkannya untuk hot reload (`src/debug/AndroidManifest.xml`); rilis tidak.
- **File sementara OCR** (PNG halaman/foto) dihapus setelah dibaca, juga bila gagal. Data bahasa disalin sekali ke penyimpanan internal aplikasi.
- **Tata letak → tabel**: kata dikelompokkan per baris (titik tengah vertikal), sel dipisah bila jarak antarkata ≥0,9× tinggi huruf, kolom dari tepi kiri sel yang berdekatan. Tanda baca dengan kotak pendek (titik, tanda hubung) tetap menempel pada kata ("09.00-10.30").
- **Sumber baris**: "Hal 1!B2" untuk PDF, "Foto!B2" untuk foto.

## Uji kalender pendidikan pengguna (emulator, 29 Nov 2026)

PDF asli pengguna (24 halaman, Jan 2026–Des 2027) dibaca di emulator ±30 detik. Semua 24 halaman dikenali sebagai kalender dan kotak merah terdeteksi (dicocokkan per bulan dengan gambar halaman). Sejak 28 Nov 2026 (build terakhir): 110 kandidat, 60 tercentang otomatis (50 dari daftar samping menunggu dicentang). Impor 60 kegiatan lalu pembatalan kelompok berhasil. Hasil baca dicocokkan dengan gambar halaman Jan, Feb, Jun, Jul, Agu, Des 2026 dan Jan–Jun, Agu 2027. Belum diuji di Galaxy A26.

Salah baca yang masih terlihat (dibiarkan untuk ditinjau pengguna di pratinjau): kata yang dipenggal tanpa tanda hubung di PDF ("MUNAQ OSYAH"), dua butir di satu kotak tanpa tanda poin terbaca sebagai satu kegiatan, teks tersembunyi/ganda dari Canva ("KOKURI KO KU RI KULER"), satu-dua judul daftar tertempel pada butir di atasnya.

## Keterbatasan C-2

- OCR hanya diuji pada gambar contoh yang bersih (emulator). Foto asli (miring, buram, tabel bergaris, tulisan tangan) belum diuji; kualitasnya bisa jauh lebih rendah.
- Belum ada koreksi perspektif (foto diambil miring); hanya putar 90° dan potong persegi.
- Tabel PDF/OCR dengan sel bergabung atau teks rata kanan bisa salah kolom; pemetaan kolom tetap bisa diubah pengguna.
- PDF berpassword tidak bisa dibuka (ditolak dengan saran membuka proteksi dulu). HEIC tetap tidak didukung.
- Kalender bulanan: susunan ditebak dari posisi tulisan dan warna kotak; grid dengan garis miring/kotak gabung yang tidak biasa, kalender mingguan, atau beberapa bulan dalam satu halaman belum didukung. Kegiatan seharian di aplikasi tidak punya notifikasi (PRD §8); bila perlu pengingat, pilih "Mulai pukul …" untuk semua.
- Kecepatan OCR dan ukuran APK di Galaxy A26 belum diukur (data bahasa menambah ±5 MB, pustaka Tesseract/PDFium menambah beberapa MB per arsitektur).
