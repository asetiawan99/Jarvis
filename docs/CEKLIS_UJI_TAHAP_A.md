# Ceklis Uji Tahap A — Galaxy A26

Uji manual prototipe UI di HP. Centang `[x]` bila lulus. Bila gagal, tulis apa yang terjadi di kolom **Catatan** (lebih baik lagi: lampirkan screenshot).

> **Ingat:** Tahap A memakai **data contoh**. Hal-hal di bagian [Bukan bug di Tahap A](#bukan-bug-di-tahap-a) memang belum ada; jangan dilaporkan sebagai kegagalan.

## 0. Catat perangkat dulu (PRD §2)

| Item | Isi |
|---|---|
| Tanggal uji | |
| Model | Samsung Galaxy A26 |
| Versi Android / One UI | Pengaturan → Tentang ponsel → Informasi perangkat lunak |
| Ruang kosong | |
| Ukuran font sistem saat uji | |
| Mode gelap sistem aktif? | |
| File APK | `pengingat-pribadi-tahap-a-debug.apk` (versi 0.1.0) |

## 1. Pemasangan

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 1.1 | Pasang APK (izinkan "instal aplikasi tak dikenal" bila diminta) | Terpasang tanpa error | [ ] | |
| 1.2 | Lihat ikon di laci aplikasi | Nama **Pengingat Pribadi** | [ ] | |
| 1.3 | Buka aplikasi pertama kali | Langsung ke Beranda; **tidak ada permintaan izin apa pun** | [ ] | |
| 1.4 | Matikan internet (mode pesawat), buka ulang | Semua tetap jalan, chip **Offline** tampil | [ ] | |

## 2. Beranda (UI-01)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 2.1 | Lihat bagian atas | "Halo, Andi", tanggal hari ini lengkap, chip Offline, label kuning **Data contoh** | [ ] | |
| 2.2 | Strip minggu | Senin–Minggu, hari ini bertanda | [ ] | |
| 2.3 | Ketuk tanggal lain di strip | Daftar agenda & ringkasan berganti ke tanggal itu | [ ] | |
| 2.4 | Kartu kuning "Kegiatan berikutnya" | Menampilkan kegiatan aktif terdekat setelah jam sekarang, dengan kategori bernama + ikon | [ ] | |
| 2.5 | Ketuk **Selesai** di kartu | Snackbar "ditandai selesai" + tombol **Urungkan**; kartu pindah ke kegiatan berikutnya | [ ] | |
| 2.6 | Ketuk **Urungkan** | Kegiatan kembali aktif | [ ] | |
| 2.7 | Ketuk **Tunda** → 10 menit | Pesan "Pengingat ditunda ke …"; jam kegiatan **tidak** berubah | [ ] | |
| 2.8 | Ringkasan "X terjadwal · Y selesai" | Angka sesuai kegiatan pada tanggal terpilih | [ ] | |
| 2.9 | Bagian **Terlewat** | Kegiatan yang jamnya lewat dan belum selesai tampil dengan label merah "Terlewat" | [ ] | |
| 2.10 | Agenda hari ini | Paling banyak 3 baris; bila lebih ada "Lihat semua" yang membuka tab Agenda | [ ] | |
| 2.11 | Ketuk baris kegiatan | Membuka Detail | [ ] | |
| 2.12 | Ketuk **+ Pengingat** | Membuka formulir Tambah kegiatan | [ ] | |

## 3. Tombol chat melayang (PRD §6, AC-02)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3.1 | Buka aplikasi pertama kali | Tombol ungu kanan bawah di atas dock, label "Asisten", petunjuk "Tahan lalu geser…" | [ ] | |
| 3.2 | Ketuk sekali | Membuka layar Asisten | [ ] | |
| 3.3 | Tahan ±½ detik lalu geser ke kiri, lepas | Tombol menempel ke tepi **kiri**; label pindah ke kanan tombol | [ ] | |
| 3.4 | Geser jauh ke bawah | Tidak bisa menutupi dock | [ ] | |
| 3.5 | Geser ke atas | Tidak bisa masuk ke area status bar | [ ] | |
| 3.6 | Tutup aplikasi (sapu dari Recent), buka lagi | Posisi tombol tetap seperti terakhir; petunjuk tidak muncul lagi | [ ] | |
| 3.7 | Putar layar / ubah ukuran font, kembali | Tombol masih di sisi yang sama dan masih terlihat | [ ] | |
| 3.8 | Pengaturan → **Reset posisi tombol chat** | Tombol kembali ke kanan bawah | [ ] | |
| 3.9 | Buka tab Pengaturan | Tombol chat **tidak** tampil di Pengaturan | [ ] | |
| 3.10 | Scroll daftar sampai bawah di Beranda/Agenda | Tombol tidak menutupi tombol aksi terakhir (masih bisa discroll) | [ ] | |

## 4. Navigasi (A4)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 4.1 | Ketuk Beranda / Agenda / Pengaturan di dock | Pindah tab; tab aktif ber-pill lavender | [ ] | |
| 4.2 | Buka Chat, Detail, Formulir, Impor | **Dock tidak tampil** di layar-layar itu | [ ] | |
| 4.3 | Di tab Agenda/Pengaturan tekan tombol **Back** Android | Kembali ke Beranda (aplikasi tidak langsung tertutup) | [ ] | |
| 4.4 | Di Beranda tekan Back | Aplikasi keluar | [ ] | |
| 4.5 | Snackbar muncul (mis. setelah Selesai) | Snackbar tampil **di atas** dock, tidak menutupinya | [ ] | |

## 5. Chat Asisten (UI-02, AC-04, AC-05)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 5.1 | Buka chat | Judul Asisten, chip Offline, banner kuning "Simulasi Tahap A" | [ ] | |
| 5.2 | Ketik `Besok jam 8 ingatkan inspeksi SP 21`, kirim | Asisten bertanya **"Jam 8 pagi atau malam?"** + pilihan Pagi/Malam | [ ] | |
| 5.3 | Pilih **Pagi (08.00)** | Kartu **Draf · Belum disimpan**: tanggal lengkap besok, 08.00, kategori Pekerjaan | [ ] | |
| 5.4 | Sebelum menekan Simpan, buka Agenda tanggal besok | Kegiatan **belum** ada | [ ] | |
| 5.5 | Kembali ke chat, tekan **Simpan** | Status berubah "Tersimpan"; kegiatan muncul di Agenda besok | [ ] | |
| 5.6 | Buat draf baru, tekan **Ubah** | Formulir terbuka berisi isi draf; "Pakai perubahan" kembali ke chat dengan draf terbarui | [ ] | |
| 5.7 | Buat draf, tekan Back sebelum Simpan | Muncul peringatan "Tinggalkan draf?" | [ ] | |
| 5.8 | **Batalkan draf** | Status "Dibatalkan"; tidak ada kegiatan baru | [ ] | |
| 5.9 | Ketik `jam 9 pagi olahraga` (tanpa tanggal) | Ditanya "Untuk tanggal berapa?" (tidak menebak) | [ ] | |
| 5.10 | Ketuk **Agenda besok** | Daftar kegiatan besok langsung tampil, tanpa konfirmasi | [ ] | |
| 5.11 | Kirim pesan, langsung ketuk **Batal** saat "Memproses…" | "Proses dibatalkan." | [ ] | |
| 5.12 | Ketik pesan yang tidak dimengerti (mis. `halo apa kabar`) | Pesan maaf + tombol **Isi formulir** | [ ] | |
| 5.13 | Keyboard HP terbuka | Kolom tulis & tombol kirim tidak tertutup keyboard | [ ] | |

## 6. Agenda (UI-03)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 6.1 | Buka tab Agenda | Kalender bulan berjalan, minggu mulai **Senin**, hari ini bertanda | [ ] | |
| 6.2 | Titik penanda di tanggal | Tampil di tanggal yang punya kegiatan | [ ] | |
| 6.3 | Panah bulan sebelumnya/berikutnya | Bulan berganti | [ ] | |
| 6.4 | Ketuk tanggal | Daftar di bawah berganti ke tanggal itu | [ ] | |
| 6.5 | Filter **Pribadi / Kuliah / Pekerjaan** (geser bila tidak muat) | Hanya kategori itu yang tampil; "Semua" mengembalikan | [ ] | |
| 6.6 | Tanggal tanpa kegiatan | Pesan "Tidak ada kegiatan" + tombol Tambah | [ ] | |
| 6.7 | Kegiatan berulang (mis. "Kuliah Basis Data", "Olahraga sore") | Muncul di minggu-minggu berikutnya | [ ] | |

## 7. Detail (UI-04)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 7.1 | Buka "Inspeksi SP 21" | Jam besar, judul, tanggal lengkap + zona (WITA), status | [ ] | |
| 7.2 | Baris Kategori / Ulangi / Pengingat / Catatan | Isi benar; kategori pakai nama + ikon | [ ] | |
| 7.3 | Tunda **30 menit** | Baris Pengingat menjadi "Ditunda ke …" | [ ] | |
| 7.4 | Tunda **Pilih waktu** | Muncul pemilih tanggal lalu jam (format 24 jam, bahasa Indonesia) | [ ] | |
| 7.5 | **Tandai selesai** | Status Selesai; tombol tunda hilang; muncul **Urungkan selesai** | [ ] | |
| 7.6 | Menu ⋮ → **Hapus** → Batal | Tidak terhapus | [ ] | |
| 7.7 | Menu ⋮ → Hapus → Hapus | Kembali ke Beranda; kegiatan hilang | [ ] | |
| 7.8 | Hapus kegiatan **berulang** | Ditanya "kemunculan ini" atau "seluruh rangkaian" | [ ] | |
| 7.9 | Banner bawah | "Isi disembunyikan di layar kunci" + label data contoh | [ ] | |

## 8. Tambah / Ubah kegiatan (UI-05)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 8.1 | Simpan dengan judul kosong | Ditolak: "Judul wajib diisi." | [ ] | |
| 8.2 | Isi judul, kategori, Simpan | Tersimpan; muncul di Agenda | [ ] | |
| 8.3 | Pilih jam yang bentrok dengan kegiatan lain | Peringatan **Waktu bentrok**, tetap boleh disimpan | [ ] | |
| 8.4 | Pilih tanggal/jam yang sudah lewat | Ditawari **Ubah waktu** atau **Simpan sebagai terlewat** (tidak otomatis dipindah ke besok) | [ ] | |
| 8.5 | Jam akhir lebih awal dari jam mulai (mis. 23.00–07.00) | Muncul pilihan **Berakhir esok hari (shift malam)**; tanpa centang ditolak | [ ] | |
| 8.6 | Nyalakan **Seharian** | Jam hilang; info "tidak mengirim notifikasi kecuali…" | [ ] | |
| 8.7 | Ulangi **Bulanan** pada tanggal 29/30/31 | Info "Bulan yang tidak memiliki tanggal … akan dilewati" | [ ] | |
| 8.8 | Ulangi **Mingguan** | Bisa memilih hari (Sen–Min) | [ ] | |
| 8.9 | Ubah sesuatu lalu tekan Back | Peringatan **Buang perubahan?** | [ ] | |
| 8.10 | Ubah kegiatan berulang lalu Simpan | Ditanya "kemunculan ini" atau "seluruh rangkaian" | [ ] | |

## 9. Impor (UI-07 s/d UI-10, simulasi)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 9.1 | Agenda → **Impor** | Daftar format, batas (20 MB, 50 halaman, 2.000 kandidat), riwayat kelompok | [ ] | |
| 9.2 | **Pilih file** | Lembar bawah berlabel simulasi dengan file contoh | [ ] | |
| 9.3 | Pilih file contoh | Layar Periksa; tombol Impor **nonaktif** sebelum nama dipilih | [ ] | |
| 9.4 | Pilih nama **Andi** | Pratinjau: 12 baru, 1 mungkin duplikat, 1 bermasalah (kode "X") | [ ] | |
| 9.5 | Baris shift malam | Jam 23.00–07.00 **(esok)** | [ ] | |
| 9.6 | Baris bermasalah | Tidak bisa dicentang; ada alasan | [ ] | |
| 9.7 | **Batal** → konfirmasi | "Tidak ada kegiatan yang dibuat"; agenda tidak berubah | [ ] | |
| 9.8 | Ulangi, **Impor 12 kegiatan** → Impor | Layar Hasil: 12 tersimpan; shift muncul di Agenda | [ ] | |
| 9.9 | **Buka kelompok** | Sumber, cakupan tanggal, jumlah, daftar kegiatan | [ ] | |
| 9.10 | **Batalkan kelompok** → konfirmasi | Shift hasil impor hilang dari Agenda; kegiatan pribadi lain tetap | [ ] | |

## 10. Pengaturan, Model lokal, Kesiapan (UI-06, UI-11, UI-12)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 10.1 | Ubah **Nama tampilan** jadi nama lain | Beranda menyapa nama baru; tetap setelah aplikasi ditutup-buka | [ ] | |
| 10.2 | **Kesiapan pengingat** | Semua "Belum diperiksa" + penjelasan; tidak ada status izin palsu | [ ] | |
| 10.3 | **Model lokal** | "Belum ada model terpasang"; tombol impor nonaktif (Tahap D) | [ ] | |
| 10.4 | **Hapus riwayat chat** → Hapus | Chat kembali ke sapaan awal; agenda **tidak** ikut terhapus | [ ] | |
| 10.5 | **Buka Asisten** dari Pengaturan | Chat terbuka (akses alternatif selain tombol melayang) | [ ] | |
| 10.6 | **Simulasi keadaan layar** → Beranda: Memuat / Kosong / Gagal | Tampilan berganti sesuai; "Kembalikan semua ke data" memulihkan | [ ] | |
| 10.7 | Cadangkan dan pulihkan | Tampil nonaktif ("Tahap B") | [ ] | |

## 11. Aksesibilitas dan tampilan (A9, AC-16)

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 11.1 | Pengaturan HP → Ukuran font **maksimum** | Semua layar tetap bisa dipakai (scroll), tidak ada teks terpotong yang menyembunyikan tombol | [ ] | |
| 11.2 | Strip minggu pada font besar | Bisa digeser ke samping | [ ] | |
| 11.3 | Nyalakan **TalkBack**, sentuh tombol chat | Dibacakan "Buka Asisten"; ada tindakan Pindah ke kiri/kanan, Reset posisi | [ ] | |
| 11.4 | TalkBack di kartu & baris agenda | Dibacakan jam, judul, **nama kategori**, status | [ ] | |
| 11.5 | Semua tombol | Mudah diketuk dengan jari (tidak terlalu kecil) | [ ] | |
| 11.6 | Pengaturan HP → Hapus animasi | Aplikasi tetap normal, perpindahan tanpa animasi | [ ] | |
| 11.7 | Navigasi gestur dan 3 tombol | Dock tidak tertutup bar navigasi | [ ] | |
| 11.8 | Bandingkan dengan mockup v1.1 | Warna, kartu, dock, chat secara umum mirip | [ ] | |

## 12. Kestabilan

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 12.1 | Pakai semua layar ±10 menit | Tidak ada force close / layar merah / beku | [ ] | |
| 12.2 | Pindah ke aplikasi lain lalu kembali | Kembali ke layar terakhir | [ ] | |
| 12.3 | Tutup paksa (sapu dari Recent), buka lagi | Agenda kembali ke **data contoh awal** (ini wajar di Tahap A) | [ ] | |

## Bukan bug di Tahap A

Fitur berikut **sengaja belum ada**; akan dikerjakan di tahap berikutnya:

- Notifikasi/alarm tidak pernah berbunyi; "Tunda" dan "Selesai" hanya mengubah data contoh (**Tahap B**).
- Perubahan agenda hilang saat aplikasi ditutup paksa (**Tahap B**, SQLite).
- Impor tidak membuka file sungguhan; memakai roster contoh (**Tahap C**).
- Chat hanya memahami perintah sederhana dengan tanggal/jam jelas; bukan AI (**Tahap D**).
- Cadangkan/pulihkan nonaktif (**Tahap B**).
- Tampilan mode gelap belum ada (tema terang saja).
- Label dock "Pengaturan" terpotong ("Pengatu…") pada font sangat besar — sudah tercatat.

## Ringkasan hasil

| | Jumlah |
|---|---|
| Lulus | |
| Gagal | |
| Dilewati | |

Keputusan: [ ] Lanjut ke Tahap B  [ ] Revisi Tahap A dulu (daftar nomor yang gagal di atas)
