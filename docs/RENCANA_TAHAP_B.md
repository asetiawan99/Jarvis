# Rencana Tahap B — Fondasi offline

Status: **B0–B12 dikerjakan (28 November 2026); menunggu uji pengguna di Galaxy A26** memakai [CEKLIS_UJI_TAHAP_B.md](CEKLIS_UJI_TAHAP_B.md).

Lingkup (PRD §3): database, tambah/ubah/hapus permanen, perulangan, alarm/notifikasi, selesai/tunda, privasi, cadangan. Fungsi inti harus lulus mode pesawat dan pengujian perangkat.

## Daftar task

| # | Task | Hasil |
|---|---|---|
| B0 | Persiapan: verifikasi dan kunci paket, tetapkan SDK, dokumen ini | Bagian "Keputusan teknis" di bawah |
| B1 | Database SQLite: skema, migrasi berversi, test migrasi | `lib/data/db/agenda_database.dart` |
| B2 | Repository SQLite menggantikan data contoh; test kontrak yang sama dengan versi memori | `SqliteAgendaRepository` |
| B3 | Zona waktu: jam lokal + zona IANA; perubahan zona → pemicu dihitung ulang + pemberitahuan | `ReminderService`, banner Beranda |
| B4 | Perencana pemicu murni: jendela 30 hari, maks 200 alarm, ID stabil, idempoten | `ReminderPlanner` |
| B5 | Penjadwal Android: AlarmManager lewat flutter_local_notifications, presisi bila diizinkan; penyelarasan saat dibuka, kembali aktif, setelah perubahan data, dan tiap 3 jam di latar (WorkManager); boot/update dipasang ulang plugin | `LocalNotificationsGateway`, `BackgroundReconcile` |
| B6 | Notifikasi: privat di layar kunci, tombol Selesai / Tunda 10 menit (butuh buka kunci), ketuk → Detail, ringkasan bila ≥ 3 terlewat | `NotificationResponder` |
| B7 | Selesai/tunda nyata: membatalkan/memindah alarm occurrence itu saja | Test `reminder_service_test` |
| B8 | Izin dan layar Kesiapan pengingat dengan status nyata dan tombol perbaikan; penjelasan izin sekali saat pertama menyimpan pengingat; penanda "terhambat" | UI-12, `ReminderFeedback` |
| B9 | Cadangan terenkripsi + pulihkan (cek versi/checksum, cadangan pra-pulih, susun ulang alarm) | `BackupService`, layar Cadangkan |
| B10 | Riwayat chat dan draf disimpan; impor (roster contoh) masuk database; label "Data contoh" hanya untuk data memori; data contoh lewat Alat pengembang | — |
| B11 | Verifikasi: format, analyze, test, APK, emulator; ceklis uji Tahap B | Laporan |
| B12 | README, laporan, PR | — |

## Keputusan teknis (B0)

### SDK Android

| Item | Nilai | Alasan |
|---|---|---|
| minSdk | **26** (Android 8.0) | Kanal notifikasi bawaan; A26 memakai Android 15 |
| targetSdk | **36** | Perilaku runtime Android 16 |
| compileSdk | **37** | Diwajibkan flutter_local_notifications 23 (hanya untuk kompilasi) |
| Desugaring | `desugar_jdk_libs 2.1.4` | Diwajibkan plugin notifikasi |

Versi Android/One UI aktual Galaxy A26 belum dicatat pengguna; isi di bagian 0 ceklis Tahap B.

### Paket (dikunci, dicek lisensi di pub cache)

| Paket | Versi | Lisensi | Peran |
|---|---|---|---|
| sqflite | ^2.4.6 | BSD-2 | Database SQLite |
| sqflite_common_ffi (dev) | ^2.4.7 | BSD-2 | SQLite di test host |
| flutter_local_notifications | ^23.0.4 | BSD-3 | Notifikasi terjadwal (AlarmManager), tombol aksi, pemasangan ulang setelah boot |
| timezone | ^0.11.2 | BSD-2 | Konversi jam lokal → instant pada zona IANA |
| flutter_timezone | ^5.1.1 | Apache-2.0 | Membaca zona IANA perangkat |
| workmanager | ^0.10.10 | MIT | Penyelarasan berkala di latar (tiap 3 jam) |
| cryptography | ^2.9.0 | Apache-2.0 | PBKDF2-HMAC-SHA256 + AES-256-GCM untuk cadangan |
| file_picker | ^13.4.1 | MIT | Pemilih file sistem untuk simpan/buka cadangan (tanpa izin penyimpanan) |

Optimasi baterai dibaca lewat kanal kecil di `MainActivity.kt` (tanpa paket tambahan).

### Izin Android

`POST_NOTIFICATIONS`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM` (diaktifkan pengguna sendiri lewat layar Kesiapan), `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`. Tidak ada izin internet atau penyimpanan. Keputusan distribusi: pasang APK langsung (sideload), jadi `USE_EXACT_ALARM` tidak dipakai.

### Penjadwalan

- Jendela alarm **30 hari**, maksimal **200** alarm terpasang (Android membatasi ±500 per aplikasi).
- Kegiatan berulang dimaterialisasi **366 hari** ke depan, diperpanjang bergulir saat aplikasi dibuka dan oleh tugas latar.
- Kegiatan seharian tidak berbunyi kecuali ditunda ke jam tertentu (PRD §10).
- Pemicu yang sudah berbunyi dicatat 2 hari agar notifikasinya ditutup bila kegiatan ditandai selesai atau dihapus.
- Setelah HP mati, plugin memasang ulang alarm; yang waktunya sudah lewat langsung tampil. Bila ≥ 3 pengingat terlewat masih tampil lebih dari 30 menit, aplikasi menggantinya dengan satu ringkasan.

### Format cadangan (`.ppbak`, versi 1)

- Amplop JSON: `format`, `version`, `kdf` (PBKDF2-HMAC-SHA256, **600.000 iterasi**, salt 16 byte), `cipher` (AES-256-GCM, nonce 12 byte), `data` (ciphertext + tag).
- Isi terdekripsi: JSON ter-gzip berisi versi skema, versi aplikasi, waktu dibuat, tabel `events`, `occurrences`, `import_batches`, pengaturan (nama tampilan, privasi layar kunci), dan checksum SHA-256.
- Tidak ikut: riwayat chat, model, file sumber.
- Pemulihan: kata sandi salah/file rusak/versi lebih baru → gagal aman tanpa mengubah data. Sebelum mengganti, data sekarang disimpan ke `sebelum_pemulihan.json.gz` di penyimpanan internal aplikasi. Lalu semua alarm lama dibatalkan dan jadwal disusun ulang.
- Waktu derivasi kunci terukur ±2,5 detik di laptop (test JIT); di HP dijalankan di isolate terpisah dengan indikator proses.

## Keputusan pengguna (28 November 2026)

- Lanjut Tahap B setelah Tahap A dinyatakan oke.
- Distribusi: sesuai saran (sideload; izin alarm presisi diaktifkan pengguna).
- **Widget layar utama Android** dikerjakan sebagai tahap kecil **setelah Tahap B** (bukan bagian Tahap B; dicatat sebagai revisi lingkup PRD §20). Di Tahap B hanya disiapkan titik sambung: `ReminderService.reconcile()` dipanggil setiap data/jadwal berubah.
- PR #1 (Tahap A) belum di-merge saat Tahap B dimulai, sehingga branch `claude/tahap-b` dibuat di atas branch Tahap A.

## Keterbatasan yang diketahui

- Layar kunci: plugin tidak mendukung "versi publik" notifikasi, jadi saat isi disembunyikan Android menampilkan nama aplikasi dan teks sistem (mis. "Konten disembunyikan"), bukan tulisan "Ada pengingat kegiatan".
- Perubahan zona saat aplikasi tertutup baru diterapkan pada penyelarasan berikutnya (aplikasi dibuka atau tugas latar ≤ 3 jam).
- Kegiatan seharian belum punya pilihan "jam pengingat" sendiri; hanya bisa lewat tunda.
- DST: Indonesia tidak memakai DST; konfirmasi jam yang tidak ada/ganda belum dibuat.
- Impor masih roster contoh (Tahap C); chat masih pengenal pola (Tahap D).
