# Ceklis Uji Tahap B — Galaxy A26

Uji fondasi offline di HP asli (PRD §17: notifikasi, Doze, reboot, layar terkunci, izin, sapu dari Recent, dan force stop **wajib** di perangkat nyata). Centang `[x]` bila lulus. Bila gagal, tulis apa yang terjadi dan **jam berapa** di kolom Catatan.

> **Penting sebelum mulai**
> - Pasang APK Tahap B **di atas** APK Tahap A (ID sama `com.antech.jarvis`). Agenda Tahap A memang hanya di memori, jadi agenda awal Tahap B **kosong**.
> - Untuk mengisi contoh cepat: Pengaturan → Alat pengembang → **Isi data contoh**.
> - Untuk uji pengingat, buat kegiatan **3–5 menit dari sekarang**, lalu tunggu.

## 0. Catat perangkat

| Item | Isi |
|---|---|
| Tanggal & jam uji | |
| Versi Android / One UI | Pengaturan → Tentang ponsel → Informasi perangkat lunak |
| Zona waktu HP | |
| Mode hemat daya aktif? | |
| File APK | `pengingat-pribadi-tahap-b-debug.apk` (versi 0.2.0) |

## 1. Pemasangan dan data permanen

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 1.1 | Pasang APK, buka | Tidak ada permintaan izin saat dibuka; agenda kosong + tombol Tambah | [ ] | |
| 1.2 | Tambah kegiatan lewat formulir | Tersimpan, muncul di Beranda/Agenda | [ ] | |
| 1.3 | Tutup paksa (sapu dari Recent), buka lagi | Kegiatan **masih ada** | [ ] | |
| 1.4 | Matikan HP, nyalakan, buka aplikasi | Kegiatan masih ada | [ ] | |
| 1.5 | Ubah kegiatan, tandai selesai, hapus, lalu tutup-buka aplikasi | Semua perubahan tetap | [ ] | |
| 1.6 | Kegiatan berulang mingguan: ubah "kemunculan ini" saja | Hanya minggu itu berubah; tetap setelah buka ulang | [ ] | |
| 1.7 | Mode pesawat: buat, ubah, selesai, tunda | Semua berjalan; tidak ada pesan butuh internet | [ ] | |

## 2. Izin notifikasi (PRD §4)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 2.1 | Simpan pengingat pertama | Muncul penjelasan **"Izinkan notifikasi?"** sebelum dialog izin Android | [ ] | |
| 2.2 | Pilih **Nanti** | Kegiatan tetap tersimpan; Beranda menampilkan banner kuning **"Pengingat terhambat"** | [ ] | |
| 2.3 | Ketuk banner → Kesiapan → **Izinkan notifikasi** | Dialog Android muncul; setelah diizinkan status "Diizinkan", banner hilang | [ ] | |
| 2.4 | Simpan pengingat berikutnya | Penjelasan izin **tidak** muncul lagi | [ ] | |
| 2.5 | Cabut izin notifikasi dari Pengaturan HP, kembali ke aplikasi | Banner "Pengingat terhambat" muncul lagi; agenda tetap bisa dipakai | [ ] | |

## 3. Kesiapan pengingat (UI-12)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3.1 | Pengaturan → Kesiapan pengingat | Status nyata: izin notifikasi, alarm presisi, optimasi baterai | [ ] | |
| 3.2 | Alarm presisi "Tidak aktif" → **Buka pengaturan alarm** → izinkan → kembali | Status berubah "Aktif" | [ ] | |
| 3.3 | Optimasi baterai → **Kecualikan dari optimasi** → izinkan → kembali | Status "Dikecualikan" | [ ] | |
| 3.4 | Baris bawah | "Jadwal disusun terakhir … · N pengingat terpasang … · zona Asia/…" | [ ] | |

## 4. Pengingat berbunyi

Lakukan dengan alarm presisi **aktif**. Catat selisih jam bunyi vs jadwal (target ±60 detik, PRD §17).

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan (selisih) |
|---|---|---|---|---|
| 4.1 | Kegiatan 3 menit lagi, aplikasi terbuka | Notifikasi muncul tepat waktu: judul + "jam · kategori" | [ ] | |
| 4.2 | Sama, aplikasi di latar belakang | Notifikasi muncul | [ ] | |
| 4.3 | Sama, aplikasi disapu dari Recent | Notifikasi tetap muncul | [ ] | |
| 4.4 | Sama, layar mati ±10 menit (Doze) | Notifikasi muncul (catat selisih) | [ ] | |
| 4.5 | Pengingat "10 menit sebelum" | Berbunyi 10 menit sebelum jam mulai | [ ] | |
| 4.6 | Kegiatan seharian | **Tidak** berbunyi | [ ] | |
| 4.7 | Kegiatan dengan "Tanpa pengingat" | Tidak berbunyi | [ ] | |
| 4.8 | Simpan kegiatan yang jamnya sudah lewat → "Simpan sebagai terlewat" | Tidak ada alarm; tampil di Terlewat | [ ] | |
| 4.9 | Matikan alarm presisi lalu ulangi 4.1 | Tetap muncul, boleh terlambat beberapa menit (catat) | [ ] | |

## 5. Tombol di notifikasi dan layar kunci

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 5.1 | HP terkunci saat notifikasi muncul | Isi tersembunyi: hanya nama aplikasi / "konten disembunyikan" | [ ] | |
| 5.2 | Pengaturan → matikan "Sembunyikan isi di layar kunci", ulangi | Judul kegiatan tampil di layar kunci | [ ] | |
| 5.3 | Saat terkunci, ketuk **Selesai** | Diminta buka kunci dulu; setelah itu kegiatan "Selesai", notifikasi hilang | [ ] | |
| 5.4 | Ketuk **Tunda 10 menit** | Pesan "Pengingat ditunda ke …"; 10 menit kemudian notifikasi muncul lagi | [ ] | |
| 5.5 | Ketuk isi notifikasi | Aplikasi membuka Detail kegiatan itu | [ ] | |
| 5.6 | Notifikasi tampil, lalu tandai selesai dari aplikasi | Notifikasi di panel ikut hilang | [ ] | |
| 5.7 | Tunda dari Detail (30 menit / pilih waktu) | Alarm pindah; jam kegiatan tidak berubah; kegiatan lain tidak bergeser | [ ] | |
| 5.8 | Hapus kegiatan yang punya pengingat | Pengingat tidak berbunyi | [ ] | |
| 5.9 | Ubah jam kegiatan | Pengingat berbunyi di jam baru, tidak di jam lama | [ ] | |

## 6. Reboot, waktu, dan zona (AC-07)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 6.1 | Buat pengingat 5 menit lagi, restart HP, **jangan buka kunci** | Notifikasi tetap muncul (catat: sebelum/sesudah buka kunci) | [ ] | |
| 6.2 | Sama, restart lalu buka kunci | Notifikasi muncul | [ ] | |
| 6.3 | Buat 3–4 pengingat berdekatan, matikan HP melewati semuanya, nyalakan, buka aplikasi | Tidak banjir: terlihat satu ringkasan "N pengingat terlewat"; kegiatan ada di bagian Terlewat | [ ] | |
| 6.4 | Ganti zona waktu HP (mis. ke WIB), buka aplikasi | Banner "Zona waktu HP berubah…"; jam kegiatan di agenda tetap sama | [ ] | |
| 6.5 | Setelah 6.4, tunggu pengingat | Berbunyi pada jam yang tertulis menurut zona baru; tidak dobel | [ ] | |
| 6.6 | Kembalikan zona, ketuk banner | Banner tertutup | [ ] | |
| 6.7 | Pengaturan aplikasi → **Paksa berhenti**, lalu tunggu pengingat | Android tidak membunyikan (wajar). Buka aplikasi → pengingat berikutnya aktif lagi | [ ] | |
| 6.8 | Pasang ulang APK yang sama (update) | Data tetap; pengingat tetap berbunyi | [ ] | |

## 7. Kegiatan berulang dan impor

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 7.1 | Pengingat harian, jam beberapa menit lagi | Berbunyi hari ini; besok di jam yang sama | [ ] | |
| 7.2 | Selesai/tunda satu kemunculan | Hanya kemunculan itu; besok tetap normal | [ ] | |
| 7.3 | Hapus "seluruh rangkaian" | Tidak ada lagi pengingat rangkaian; riwayat selesai tetap | [ ] | |
| 7.4 | Impor roster contoh (nama Andi) | Shift tersimpan permanen (tetap setelah buka ulang) | [ ] | |
| 7.5 | Batalkan kelompok impor | Shift hilang dan pengingatnya tidak berbunyi; kegiatan lain tetap | [ ] | |

## 8. Chat

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 8.1 | Buat draf di chat, tutup aplikasi sebelum Simpan, buka lagi | Riwayat & draf masih ada; agenda belum berisi kegiatan itu | [ ] | |
| 8.2 | Simpan draf | Status "Tersimpan"; pesan menyebut pengingat; pengingat berbunyi | [ ] | |
| 8.3 | Pengaturan → Hapus riwayat chat | Chat kosong; agenda tetap | [ ] | |

## 9. Cadangan dan pulihkan (AC-15)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 9.1 | Pengaturan → Cadangkan dan pulihkan → **Buat cadangan**, kata sandi 8+ karakter | Pemilih file Android terbuka; file `pengingat-pribadi-…ppbak` tersimpan | [ ] | |
| 9.2 | Kata sandi < 8 / tidak sama | Ditolak dengan pesan jelas | [ ] | |
| 9.3 | Catat lama proses enkripsi | Ada indikator proses; UI tidak membeku | [ ] | detik: |
| 9.4 | Ubah/hapus beberapa kegiatan, lalu **Pulihkan dari file** dengan kata sandi benar | Ringkasan isi + konfirmasi; setelah pulih, data kembali seperti saat cadangan | [ ] | |
| 9.5 | Pengingat setelah pulih | Berbunyi sesuai data hasil pulih; pengingat data lama tidak berbunyi | [ ] | |
| 9.6 | Pulihkan dengan kata sandi salah | "Kata sandi salah atau file rusak…"; data tidak berubah | [ ] | |
| 9.7 | Pilih file lain (mis. foto) | Ditolak aman | [ ] | |

## 10. Kestabilan dan tampilan

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 10.1 | Pakai ±15 menit dengan ±50 kegiatan (Isi data contoh beberapa kali) | Tidak lambat / force close | [ ] | |
| 10.2 | Lama buka aplikasi dingin (setelah sapu dari Recent) | Catat detik; tidak macet | [ ] | detik: |
| 10.3 | Font maksimum: Kesiapan, Cadangkan, banner Beranda | Bisa dipakai, tidak terpotong | [ ] | |
| 10.4 | Ulangi ceklis Tahap A bagian 2–9 secara singkat | Tidak ada kemunduran | [ ] | |

## Bukan bug di Tahap B

- Layar kunci menampilkan teks sistem Android ("konten disembunyikan"), bukan "Ada pengingat kegiatan".
- Suara/getar mengikuti pengaturan notifikasi Android; mode Jangan Ganggu bisa membisukan.
- Setelah **Paksa berhenti**, pengingat tidak berbunyi sampai aplikasi dibuka lagi (aturan Android).
- Tanpa alarm presisi, pengingat boleh terlambat beberapa menit.
- Impor masih roster contoh (Tahap C); chat masih pengenal pola (Tahap D); belum ada widget (tahap kecil setelah B).
- Debug APK lebih lambat dibuka daripada APK rilis.

## Ringkasan hasil

| | Jumlah |
|---|---|
| Lulus | |
| Gagal | |
| Dilewati | |

Keputusan: [ ] Lanjut (widget, lalu Tahap C)  [ ] Revisi Tahap B dulu (daftar nomor yang gagal)
