# Ceklis Uji Tahap C-1 — Impor XLSX, CSV, ICS (Galaxy A26)

Centang `[x]` bila lulus. Bila gagal, tulis apa yang terjadi (sebaiknya dengan screenshot dan nama file yang dipakai).

> **Siapkan file** di HP (folder Download atau Drive yang tersimpan lokal):
> - roster shift Anda sendiri (.xlsx), atau salinannya;
> - jadwal kuliah/kerja dalam .xlsx atau .csv;
> - kalender .ics (mis. ekspor dari Google Calendar: Setelan → Impor & ekspor → Ekspor);
> - satu file .xls lama atau .pdf untuk uji penolakan.
>
> File diproses di HP saja. Hasil impor bisa dibatalkan per kelompok tanpa menyentuh kegiatan lain.

## 0. Catat

| Item | Isi |
|---|---|
| Tanggal uji | |
| File yang dipakai (nama, ukuran) | |
| APK | `pengingat-pribadi-tahap-c1-debug.apk` (versi 0.3.0) |

## 1. Pilih file dan penolakan

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 1.1 | Agenda → Impor → Pilih file → File di HP | Pemilih file Android terbuka; tidak ada permintaan izin penyimpanan | [ ] | |
| 1.2 | Pilih file .xls lama | "Format XLS lama belum didukung…" + saran simpan .xlsx/.csv | [ ] | |
| 1.3 | Pilih file .pdf atau foto | "menyusul di Tahap C-2" | [ ] | |
| 1.4 | Pilih file > 20 MB (bila ada) | Ditolak dengan pesan batas | [ ] | |
| 1.5 | Pilih file besar, ketuk **Batal** saat "Membaca…" | Kembali tanpa ada yang tersimpan | [ ] | |

## 2. Roster shift XLSX (file asli Anda)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 2.1 | Pilih roster .xlsx | Layar "Periksa file"; mode **Roster** terpilih otomatis bila tanggal ada di kolom | [ ] | |
| 2.2 | Pratinjau isi | Baris tanggal tersorot; isi sesuai file | [ ] | |
| 2.3 | Sebelum memilih nama | "Lanjut ke pratinjau" nonaktif; diminta memilih nama target | [ ] | |
| 2.4 | Pilih nama Anda | Daftar kode (S, M, OFF, …) muncul, belum dipetakan | [ ] | |
| 2.5 | Petakan setiap kode (arti, jam, atau Seharian) | Shift malam ditandai "Berakhir esok hari" | [ ] | |
| 2.6 | **Simpan preset**, keluar, impor file lagi, **Pakai preset** | Arti kode terisi lagi | [ ] | |
| 2.7 | Bila header hanya nomor hari (1, 2, 3…) | Diminta memilih bulan dan tahun | [ ] | |
| 2.8 | Lanjut ke pratinjau | Jumlah Baru/Bermasalah masuk akal; kode tak dipetakan = Bermasalah dan tidak bisa dicentang | [ ] | |
| 2.9 | Cek beberapa baris | Tanggal dan jam sama dengan file; shift malam berakhir esok | [ ] | |
| 2.10 | Jadwal nama orang lain | Tidak ikut | [ ] | |
| 2.11 | **Impor** | Hasil: N tersimpan; agenda berisi shift; pengingat shift berbunyi | [ ] | |

## 3. Jadwal tabel XLSX / CSV

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3.1 | Pilih jadwal tabel | Mode **Tabel**; kolom judul/tanggal/jam tertebak dari judul kolom | [ ] | |
| 3.2 | Ubah pilihan kolom bila salah | Pratinjau ikut berubah | [ ] | |
| 3.3 | Tanggal seperti 01/02/2027 | Diminta memilih urutan Hari/Bulan atau Bulan/Hari | [ ] | |
| 3.4 | Tanggal tanpa tahun | Diminta memilih tahun | [ ] | |
| 3.5 | Jam "07.00-15.00" di satu kolom | Terbaca mulai dan selesai | [ ] | |
| 3.6 | Baris tanpa jam | Jadi kegiatan seharian tanpa pengingat | [ ] | |
| 3.7 | Baris rusak (judul kosong, tanggal salah) | Bermasalah dengan alasan; bisa diperbaiki lewat ikon pensil lalu ikut diimpor | [ ] | |
| 3.8 | CSV: ganti pemisah dan encoding | Kolom dan huruf (é, dll.) terbaca benar | [ ] | |
| 3.9 | Pengingat untuk semua | Semua kegiatan berjam ikut berubah | [ ] | |

## 4. Kalender ICS

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 4.1 | Pilih file .ics | Jumlah kejadian dan yang berulang tampil; bisa memilih tanggal mulai, kategori, pengingat | [ ] | |
| 4.2 | Jam kegiatan | Sama dengan di kalender asal (zona disesuaikan ke zona HP) | [ ] | |
| 4.3 | Kegiatan berulang mingguan biasa | Jadi satu rangkaian (detail: "Setiap minggu …") | [ ] | |
| 4.4 | Kegiatan dengan pengecualian/pindah jadwal | Diuraikan per tanggal dengan keterangan; tanggal yang dikecualikan tidak ada | [ ] | |
| 4.5 | Kegiatan dibatalkan di kalender asal | Bermasalah "Dibatalkan…", tidak diimpor | [ ] | |
| 4.6 | Kegiatan lama (sebelum tanggal mulai) | Tidak ikut | [ ] | |

## 5. Duplikat, pembaruan, pembatalan

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 5.1 | Impor file yang **sama persis** lagi | Dialog "File ini sudah pernah diimpor" → Abaikan / Periksa | [ ] | |
| 5.2 | Periksa | Semua "Tidak berubah", tidak ada yang tercentang | [ ] | |
| 5.3 | Ubah 1–2 baris di file (jam/judul), hapus 1 baris; buka kelompok → **Perbarui dari file baru** | Pratinjau: "Berubah" dengan jadwal lama dicoret, dan bagian "Tidak ada lagi di file" | [ ] | |
| 5.4 | Sebelumnya ubah satu kegiatan hasil impor di aplikasi | Ditandai "sudah Anda ubah"; tidak tercentang otomatis | [ ] | |
| 5.5 | Mode "Ganti yang belum selesai" → Perbarui | Yang berubah diganti, yang hilang dibatalkan, yang sudah selesai tetap ada | [ ] | |
| 5.6 | Mode "Tambah yang baru saja" | Kegiatan lama tidak berubah | [ ] | |
| 5.7 | Kegiatan lain yang sama judul dan jamnya | Ditandai "Mungkin duplikat", tidak tercentang | [ ] | |
| 5.8 | **Batal** di pratinjau | "Tidak ada kegiatan yang dibuat"; agenda tidak berubah | [ ] | |
| 5.9 | Batalkan kelompok | Semua kegiatan aktif kelompok hilang beserta pengingatnya; kegiatan pribadi lain tetap | [ ] | |

## 6. Lain-lain

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 6.1 | Impor roster/jadwal ±1 tahun (ratusan baris) | Tidak membeku; catat lama membaca dan menyimpan | [ ] | detik: |
| 6.2 | Cadangkan → pulihkan setelah impor | Kelompok impor dan pembaruannya tetap berfungsi | [ ] | |
| 6.3 | Font maksimum: Periksa file, Pratinjau | Bisa dipakai, tombol tidak tertutup | [ ] | |
| 6.4 | Ceklis Tahap B singkat (pengingat, selesai, tunda) | Tidak ada kemunduran | [ ] | |

## Bukan bug di C-1

- PDF dan foto belum didukung (Tahap C-2).
- Kode roster yang tidak dipetakan tidak diimpor (memang harus dipetakan atau dibiarkan bermasalah).
- Pola berulang yang tidak bisa diedit di aplikasi diuraikan menjadi kegiatan tetap per tanggal.

## Ringkasan

| | Jumlah |
|---|---|
| Lulus | |
| Gagal | |
| Dilewati | |

Keputusan: [ ] Lanjut C-2 (PDF & foto)  [ ] Revisi C-1 dulu
