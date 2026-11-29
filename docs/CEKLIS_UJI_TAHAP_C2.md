# Ceklis Uji Tahap C-2 — Impor PDF dan Foto/OCR (Galaxy A26)

Uji ini dijalankan **setelah Tahap D**, bersama ceklis C-1, karena APK untuk HP baru dibuat setelah Tahap D (keputusan pengguna 29 Nov 2026).

Centang `[x]` bila lulus. Bila gagal, tulis apa yang terjadi (sebaiknya dengan screenshot dan nama file yang dipakai).

> **Siapkan file** di HP:
> - jadwal/roster dalam **PDF teks** (PDF yang teksnya bisa diblok/disalin, mis. ekspor dari Excel/Word);
> - jadwal dalam **PDF hasil scan** (dipindai, teksnya tidak bisa diblok);
> - **foto** jadwal (JPG/PNG): satu yang lurus dan jelas, satu yang miring atau diputar;
> - bila ada: PDF berpassword.
>
> Semua dibaca di HP. Tidak ada yang diunggah. OCR bisa salah baca, jadi setiap baris hasil OCR harus dicocokkan dengan sumbernya.

## 0. Catat

| Item | Isi |
|---|---|
| Tanggal uji | |
| File yang dipakai (nama, jumlah halaman) | |
| APK | dibuat setelah Tahap D (versi ≥ 0.4.0) |
| Ukuran APK terpasang (Setelan → Aplikasi → Pengingat Pribadi → Penyimpanan) | |

## 1. PDF teks

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 1.1 | Agenda → Impor → Pilih file → pilih PDF teks | Layar "Periksa file"; tidak ada tombol OCR | [ ] | |
| 1.2 | Pilihan **Halaman** | Ada "Hal 1", "Hal 2", …, dan gabungan "Hal 1–N" bila >1 halaman | [ ] | |
| 1.3 | Pratinjau isi | Kolom tersusun seperti tabel di PDF; jam seperti "07.00-15.00" tidak terpecah | [ ] | |
| 1.4 | **Lihat sumber** | Gambar halaman tampil, bisa diperbesar dengan dua jari | [ ] | |
| 1.5 | Pilih mode Tabel/Roster dan kolom, lalu pratinjau | Tanggal dan jam sama dengan PDF; sumber baris "Hal 1!B2" | [ ] | |
| 1.6 | Impor, lalu batalkan kelompok | Tersimpan, lalu hilang bersih | [ ] | |

## 2. PDF scan

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 2.1 | Pilih PDF scan | Spanduk "Halaman ini hasil scan…", tombol **Baca teks (OCR)**; pratinjau berisi "Belum ada teks…" | [ ] | |
| 2.2 | Baca teks (OCR) | Proses beberapa detik; tabel muncul; spanduk "Dibaca dengan OCR…" | [ ] | detik: |
| 2.3 | Halaman lain | OCR per halaman, dijalankan saat diminta | [ ] | |
| 2.4 | Pratinjau | Setiap baris bertanda **Periksa dulu**, tidak ada yang tercentang | [ ] | |
| 2.5 | Ikon sumber di kanan atas Pratinjau | Gambar halaman untuk dicocokkan | [ ] | |
| 2.6 | Perbaiki satu baris lewat ikon pensil | Tanda "Periksa dulu" hilang, baris ikut tercentang | [ ] | |
| 2.7 | Centang yang sudah dicocokkan → Impor | Hanya yang dicentang tersimpan | [ ] | |

## 3. Foto

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3.1 | Pilih foto jadwal | Layar "Siapkan foto" dengan kotak potong | [ ] | |
| 3.2 | Putar kiri/kanan | Foto berputar 90°; kotak kembali penuh | [ ] | |
| 3.3 | Geser keempat sudut kotak | Sudut mudah disentuh; tidak memicu gestur "kembali" Android | [ ] | |
| 3.4 | Potong hanya tabel → **Baca teks** | Hasil lebih rapi daripada tanpa dipotong | [ ] | detik: |
| 3.5 | Foto yang tulisannya miring/diputar | Setelah diputar tegak, terbaca | [ ] | |
| 3.6 | Foto gelap/kosong | Pesan "Tidak ada teks yang terbaca…" dengan saran | [ ] | |
| 3.7 | Pratinjau | Semua "Periksa dulu", tidak tercentang; sumber "Foto!B2" | [ ] | |
| 3.8 | Tombol **Batal** saat "Membaca teks dari foto…" | Kembali tanpa ada yang tersimpan | [ ] | |

## 3A. Kalender bulanan (kalender pendidikan)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3A.1 | Pilih PDF kaldik (kalender bulanan) | Mode **Kalender** terpilih; "Isi kalender": rentang bulan, jumlah kegiatan di kotak dan daftar samping, kotak merah | [ ] | detik: |
| 3A.2 | Contoh hasil baca | Tanggal dan judul sama dengan kalender | [ ] | |
| 3A.3 | Halaman: pilih satu bulan saja | Hanya bulan itu | [ ] | |
| 3A.4 | Impor mulai: ubah tanggal | Kegiatan sebelum tanggal itu tidak ikut | [ ] | |
| 3A.5 | Waktu kegiatan: "Mulai pukul 07.00" + pengingat | Kegiatan berjam dengan pengingat; yang jamnya tertulis di kotak memakai jam itu | [ ] | |
| 3A.6 | Pratinjau | Kegiatan melebar dibuat per hari ("Hari 1 dari 3"); kotak merah bercatatan; daftar samping tidak tercentang | [ ] | |
| 3A.7 | Impor → Agenda | Kegiatan muncul di tanggal yang benar | [ ] | |
| 3A.8 | Impor file `kaldik_2026-2027_siap_impor.xlsx` (sheet Jadwal, mode Tabel) | Terbaca otomatis tanpa memilih urutan tanggal; 61 baris | [ ] | |
| 3A.9 | Template `template_jadwal.xlsx` setelah diisi jadwal sendiri | Terbaca otomatis | [ ] | |

## 4. Penolakan dan privasi

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 4.1 | PDF berpassword | "PDF dilindungi kata sandi…" dengan saran | [ ] | |
| 4.2 | Foto HEIC | Ditolak dengan saran ubah ke JPG | [ ] | |
| 4.3 | Mode pesawat, lalu OCR | Tetap berjalan (tanpa jaringan) | [ ] | |
| 4.4 | Setelan → Aplikasi → Pengingat Pribadi → Izin | Tidak ada izin kamera atau penyimpanan (APK debug memuat izin internet hanya untuk alat pengembang Flutter; APK rilis tidak) | [ ] | |

## 5. Lain-lain

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 5.1 | PDF 10+ halaman | Tidak membeku; catat lama membaca | [ ] | detik: |
| 5.2 | Font maksimum: Siapkan foto, Periksa file | Tombol tidak tertutup | [ ] | |
| 5.3 | Ceklis C-1 singkat (XLSX/CSV/ICS) | Tidak ada kemunduran | [ ] | |

## Bukan bug di C-2

- OCR salah baca huruf/angka pada foto buram atau tulisan tangan: itu sebabnya setiap baris wajib dicek. Laporkan bila salahnya sangat sering pada foto yang jelas.
- Foto yang diambil miring (perspektif) belum diluruskan otomatis; potong sedekat mungkin ke tabel.
- PDF berpassword memang ditolak.
- Kalender bulanan: kata yang dipenggal tanpa tanda hubung di PDF, atau dua kegiatan dalam satu kotak tanpa tanda poin, terbaca kurang rapi; perbaiki lewat ikon pensil di pratinjau.

## Ringkasan

| | Jumlah |
|---|---|
| Lulus | |
| Gagal | |
| Dilewati | |
