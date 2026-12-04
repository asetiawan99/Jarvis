# Ceklis Uji Tahap D — AI Lokal (Galaxy A26)

Dijalankan setelah Tahap D selesai, bersama ceklis C-1 dan C-2, memakai APK yang dibuat saat itu.

Centang `[x]` bila lulus. Catat angka di tabel pengukuran. Bila gagal, tulis yang terjadi (sebaiknya dengan screenshot).

> Siapkan Wi-Fi untuk unduhan (Qwen3-0.6B 484 MB). Uji sisanya dalam **mode pesawat**.

## 0. Catat

| Item | Isi |
|---|---|
| Tanggal uji | |
| Versi Android / One UI | |
| Ruang kosong sebelum uji | |
| APK (versi) | |

## 1. Katalog dan unduhan

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 1.1 | Pengaturan → AI Lokal | Tiga model: Ringan 0.6B (Rekomendasi A26, 484 MB), Menengah 1.7B (1,28 GB), Lanjutan 4B (Eksperimental, 2,50 GB); ruang kosong tampil | [ ] | |
| 1.2 | Detail file salah satu model | Sumber, revisi, ukuran byte, SHA-256, lisensi Apache-2.0 | [ ] | |
| 1.3 | Unduh 0.6B → Batal di dialog | Tidak ada yang diunduh | [ ] | |
| 1.4 | Unduh 0.6B → Unduh | Progres MB dan persen berjalan | [ ] | |
| 1.5 | Di tengah unduhan nyalakan mode pesawat | "Unduhan terhenti… Coba lagi melanjutkan dari X MB" | [ ] | |
| 1.6 | Matikan mode pesawat → Coba lagi | Melanjutkan dari X MB, bukan dari 0 | [ ] | |
| 1.7 | Selesai | "Memeriksa ukuran dan checksum…" lalu "Terpasang · terverifikasi" | [ ] | |
| 1.8 | Unduh 1.7B lalu Batalkan di tengah | "Unduhan dibatalkan"; ruang kosong kembali | [ ] | |
| 1.9 | Saat satu model mengunduh | Tombol Unduh model lain nonaktif | [ ] | |

## 2. Aktifkan, ganti, hapus

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 2.1 | Aktifkan 0.6B | "Aktif · siap"; Pengaturan menampilkan "AI Lokal · Qwen3-0.6B" | [ ] | detik muat: |
| 2.2 | Tutup aplikasi dari Recent, buka lagi → AI Lokal | Model aktif tetap Qwen3-0.6B ("dimuat saat chat dipakai") | [ ] | |
| 2.3 | (Bila 1.7B terpasang) Aktifkan 1.7B, lalu kembali ke 0.6B | Berganti tanpa crash; hanya satu model aktif | [ ] | |
| 2.4 | Hapus model aktif | Status "Pola dan formulir"; riwayat chat dan agenda tetap ada | [ ] | |
| 2.5 | Setelah semua model dihapus | Chat tetap bisa membuat pengingat lewat pola dan formulir; alarm tetap berbunyi | [ ] | |

## 3. Chat dengan model (mode pesawat)

| No | Pesan | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3.1 | "tolong atur rapat tim besok jam 7 pagi ya" | Draf "Rapat tim", besok 07.00, label "Usulan dari model lokal"; baru tersimpan setelah Simpan | [ ] | detik sampai draf: |
| 3.2 | "nanti malam jam 8 nonton bareng teman" | Draf hari ini 20.00 | [ ] | |
| 3.3 | "besok jam 8 ketemu dosen" | Ditanya "Jam 8 pagi atau malam?" | [ ] | |
| 3.4 | "servis motor" | Ditanya tanggal (tidak dikarang) | [ ] | |
| 3.5 | "apa saja agendaku besok?" | Daftar agenda besok | [ ] | |
| 3.6 | Kirim pesan lalu ketuk Batal saat memproses | "Proses dibatalkan"; tidak ada yang tersimpan | [ ] | |
| 3.7 | 10 pesan berturut-turut | Tidak crash, layar tidak membeku | [ ] | |
| 3.8 | Pengingat dari draf 3.1 (ubah jamnya 2 menit lagi) | Notifikasi muncul dalam mode pesawat | [ ] | |

## 3A. Chat: ubah, batal, selesai, tunda

| No | Pesan | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3A.1 | Buat "rapat tim besok jam 8 pagi" → Simpan, lalu "ubah yang tadi jadi jam 10 pagi" | Kartu "Ubah jadwal" dengan "Sebelumnya: … 08.00"; Jalankan → agenda 10.00 | [ ] | |
| 3A.2 | "batalkan rapat" saat ada dua rapat | Pilihan dua kegiatan | [ ] | |
| 3A.3 | Kegiatan mingguan → "batalkan kuliah …" | Pilihan "Kemunculan ini" / "Rangkaian (N)" | [ ] | |
| 3A.4 | "minum obat sudah selesai" | Kartu "Tandai selesai"; Jalankan → selesai | [ ] | |
| 3A.5 | "tunda 15 menit" setelah notifikasi berbunyi | Pengingat berbunyi lagi 15 menit kemudian | [ ] | |
| 3A.6 | Tekan "Jangan" di kartu | "Tidak ada yang berubah" | [ ] | |

## 3B. Impor file model dan uji 100 perintah

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3B.1 | Salin `Qwen3-0.6B-Q4_K_M.gguf` ke Download → AI Lokal → Impor file model dari HP | "Qwen3-0.6B terpasang dari file" | [ ] | detik: |
| 3B.2 | Impor file lain (mis. PDF) | Ditolak: tidak cocok dengan katalog | [ ] | |
| 3B.3 | Pengaturan → Alat pengembang → Jalankan uji 100 perintah (mode pesawat) | LULUS GERBANG: YA; catat p50/p95 | [ ] | p50: p95: |

## 3C. Widget dan merek RITME

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3C.1 | Layar utama → tahan → Widget → RITME · Berikutnya | Kegiatan terdekat dan berikutnya tampil | [ ] | |
| 3C.2 | Tambah/ubah kegiatan di aplikasi | Widget ikut berubah | [ ] | |
| 3C.3 | Tunggu kegiatan teratas lewat | Widget menampilkan kegiatan berikutnya | [ ] | |
| 3C.4 | Ikon aplikasi, layar pembuka, ikon notifikasi, ikon bertema (Android 13+) | Logo Poros RITME | [ ] | |

## 4. Pengukuran (Galaxy A26)

RAM: Pengaturan → Opsi pengembang → Layanan yang berjalan → RITME (atau Pengaturan → Perawatan perangkat → Memori).

| Ukuran | Qwen3-0.6B | Qwen3-1.7B (opsional) |
|---|---|---|
| Waktu muat pertama (Aktifkan sampai "siap") | | |
| Waktu sampai draf, pesan pertama (dingin) | | |
| Waktu sampai draf, pesan berikutnya (hangat, p50 dari 5) | | |
| RAM aplikasi saat model siap | | |
| Suhu/HP terasa panas setelah 20 pesan? | | |
| Crash/force close | | |

Target awal PRD §12: respons hangat sederhana p95 ≤ 5 detik; batas 20 detik lalu formulir ditawarkan.

## 3D. Revisi 0.5.1

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3D.1 | HP mode suara (bukan getar), volume notifikasi 0, volume alarm terdengar → Kesiapan pengingat → Uji suara pengingat | Notifikasi "Uji suara pengingat" muncul dan berbunyi nada alarm | [ ] | |
| 3D.1b | Sama, tetapi HP mode getar | Catat: hanya getar atau ikut berbunyi (di emulator Android 16 hanya getar) | [ ] | |
| 3D.2 | Buat pengingat 2 menit lagi, kunci layar | Berbunyi dengan nada alarm saat waktunya | [ ] | |
| 3D.3 | Pengaturan HP → Aplikasi → RITME → Notifikasi | Hanya satu kategori "Pengingat kegiatan" | [ ] | |
| 3D.4 | Beranda dan Chat | Tidak ada chip "Offline" | [ ] | |
| 3D.5 | Tab Agenda | Tidak ada tombol chat melayang; Beranda masih ada | [ ] | |
| 3D.6 | Agenda: geser kalender ke kiri lalu ke kanan | Pindah ke bulan berikutnya lalu kembali; ketuk tanggal tetap memilih tanggal | [ ] | |
| 3D.7 | Pasang 0.5.1 di atas 0.5.0, buka Agenda, pindah bulan beberapa kali dalam 1 menit pertama | Tidak muncul "Gagal memuat data"; kegiatan lama tetap ada | [ ] | |

## 3E. Versi 0.6.0: kategori, alarm, Beranda

| No | Langkah | Hasil yang diharapkan | Lulus | Catatan |
|---|---|---|---|---|
| 3E.1 | Pasang 0.6.0 di atas 0.5.x | Terpasang tanpa hapus; kegiatan lama tetap di kategorinya | [ ] | |
| 3E.2 | Pengaturan → Kategori | 9 kategori dengan warna dan ikon | [ ] | |
| 3E.3 | Tambah kategori "Arisan" (warna/ikon pilih sendiri, kata kunci "kocok") | Muncul di formulir, filter Agenda, dan chat "kocok arisan besok jam 4 sore" | [ ] | |
| 3E.4 | Ubah nama kategori, lalu lihat Agenda dan widget | Nama baru tampil | [ ] | |
| 3E.5 | Hapus kategori yang dipakai | Diminta pilih kategori tujuan; kegiatan pindah | [ ] | |
| 3E.6 | Kesiapan pengingat → Izinkan layar penuh, lalu Uji alarm (5 detik), HP **senyap** dan terkunci | Layar alarm penuh muncul, nada alarm berbunyi | [ ] | |
| 3E.7 | Buat kegiatan Rapat Koordinasi 2 menit lagi (Alarm), HP senyap | Alarm berbunyi; Tunda 5 menit → berbunyi lagi 5 menit kemudian; detail menunjukkan "Ditunda ke …" | [ ] | |
| 3E.8 | Biarkan alarm berbunyi tanpa disentuh | Berhenti sendiri setelah 10 menit; muncul "Alarm tidak dimatikan" | [ ] | |
| 3E.9 | Restart HP sebelum alarm berbunyi | Alarm tetap berbunyi pada waktunya | [ ] | |
| 3E.10 | Beranda | Tidak ada strip 7 hari; ada Hari ini dan Besok (bisa dilipat) | [ ] | |
| 3E.11 | Kegiatan tanpa jam | Label "Tanpa jam" (bukan "Seharian") | [ ] | |
| 3E.12 | Alat pengembang → Jalankan uji 200 perintah (mode pesawat, model aktif) | Catat akurasi, tebakan, p50/p95 | [ ] | |
| 3E.13 | Alat pengembang → Ekspor kalimat chat | File .txt berisi kalimat Anda saja | [ ] | |
| 3E.14 | (0.6.1) Tanggal dengan 2–3 kegiatan berbeda kategori | Titik sebanyak kegiatan, warna masing-masing kategori; >3 kegiatan: 3 titik + "+" | [ ] | |
| 3E.15 | (0.6.1) Filter kategori di Agenda | Berwarna sesuai kategori; yang dipilih berwarna penuh dengan centang | [ ] | |
| 3E.16 | (0.6.1) Pengaturan → Kategori | Tertulis "Agenda Yayasan" | [ ] | |

## Bukan bug di tahap ini

- Model 0.6B kadang salah menebak judul; aplikasi memakai judul dari pengenal pola bila judul model tidak tertulis di pesan. Perbaiki lewat "Ubah" pada draf.
- Ubah/batalkan/tandai selesai/tunda lewat chat belum tersedia (pakai tombol di layar).
- Model 4B eksperimental; mungkin terlalu berat untuk A26.
