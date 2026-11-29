# RITME — Reminder Tanggal dan Manajemen Event (Permata Hati)

Aplikasi Android pribadi (Flutter, offline) untuk mengelola kegiatan pribadi, kuliah, dan pekerjaan lewat agenda dan chat.

> **Status: Tahap D selesai, menunggu uji Galaxy A26.** Merek RITME (logo Poros, palet hijau-ivory), widget "RITME · Berikutnya", chat ubah/batal/selesai/tunda, gerbang 100 perintah, dan persiapan rilis bertanda tangan ([docs/RILIS.md](docs/RILIS.md)). Sebelumnya: **AI Lokal (Pengaturan → AI Lokal: unduh, verifikasi, aktifkan, ganti, hapus model Qwen; chat memakai model untuk kalimat bebas, tetap lewat draf).** Sebelumnya: **Tahap C-2 (impor PDF dan foto/OCR).** Agenda tersimpan permanen di SQLite, pengingat berbunyi lewat notifikasi Android, cadangan terenkripsi tersedia, dan jadwal bisa diimpor dari XLSX (tabel atau roster shift), CSV, ICS, PDF teks, PDF scan, foto JPG/PNG (OCR Tesseract di HP), serta kalender bulanan (kalender pendidikan) dengan pratinjau, duplikat, pembaruan, dan pembatalan kelompok. Model AI lokal (Tahap D) **belum** ada. APK untuk uji HP dibuat setelah Tahap D. Lihat [Daftar simulasi](#daftar-simulasi-dan-yang-belum-terintegrasi).

- PRD: [docs/PRD_Pengingat_Pribadi_Android_v1.0.md](docs/PRD_Pengingat_Pribadi_Android_v1.0.md)
- Rencana Tahap A: [docs/RENCANA_TAHAP_A.md](docs/RENCANA_TAHAP_A.md)
- Rencana Tahap B (paket, SDK, format cadangan): [docs/RENCANA_TAHAP_B.md](docs/RENCANA_TAHAP_B.md)
- Rencana Tahap C (impor): [docs/RENCANA_TAHAP_C.md](docs/RENCANA_TAHAP_C.md)
- Rencana Tahap D (asisten lokal, katalog model): [docs/RENCANA_TAHAP_D.md](docs/RENCANA_TAHAP_D.md)
- Rilis (kunci, verifikasi developer Android, regulasi): [docs/RILIS.md](docs/RILIS.md) · [Kebijakan privasi](docs/KEBIJAKAN_PRIVASI.md)
- Mockup UI v1.1: [docs/mockup/ui-v1.1.png](docs/mockup/ui-v1.1.png)
- Screenshot ukuran Galaxy A26: [docs/screenshots/](docs/screenshots/)
- Ceklis uji manual di HP: [Tahap A](docs/CEKLIS_UJI_TAHAP_A.md), [Tahap B](docs/CEKLIS_UJI_TAHAP_B.md), [Tahap C-1](docs/CEKLIS_UJI_TAHAP_C1.md), [Tahap C-2](docs/CEKLIS_UJI_TAHAP_C2.md), [Tahap D](docs/CEKLIS_UJI_TAHAP_D.md)

| Identitas | Nilai |
|---|---|
| Application ID | `com.antech.ritme` |
| Nama tampil | RITME |
| Flutter / Dart | **3.47.4** stable / 3.13.3 (dikunci di `pubspec.yaml`) |
| Min / target / compile SDK | 26 / 36 / 37 (compile 37 diwajibkan plugin notifikasi) |
| Versi aplikasi | 0.5.0 (Tahap D) |

## Menjalankan

Persiapan: Flutter 3.47.4, Android SDK platform 36 **dan 37**, dan JDK 17 atau lebih baru.

```powershell
flutter pub get
flutter run              # ke HP/emulator yang tersambung
```

### Pemeriksaan (harus hijau sebelum commit)

```powershell
dart format --output=none --set-exit-if-changed lib test test_screenshots
flutter analyze
flutter test
```

### Screenshot ukuran A26 (1080 × 2340)

```powershell
flutter test test_screenshots --update-goldens
```

Hasilnya ada di `docs/screenshots/`. Ini render dari widget test dengan jam tetap (Jumat, 27 November 2026, 07.00) dan data contoh di memori, **bukan** tangkapan layar dari HP.

### APK debug

```powershell
flutter build apk --debug
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

### Lewat Docker (Linux, bisa diulang)

Image dibangun dari Flutter 3.47.4 dan Android SDK 36/37. Build gagal bila format, analyze, test, atau build APK gagal.

```powershell
docker build -t jarvis-tahap-a .
docker create --name jarvis-apk jarvis-tahap-a
docker cp jarvis-apk:/out/app-debug.apk build/app-debug-docker.apk
docker rm jarvis-apk
```

CI GitHub Actions (`.github/workflows/ci.yml`) menjalankan langkah yang sama dan mengunggah APK debug sebagai artefak.

## Struktur

```
lib/
  main.dart                 titik masuk; memasang layanan
  app/                      AppScope, rute, ChatController, ReminderService
                            (penyelarasan pengingat), NotificationResponder
  domain/                   model, aturan waktu/ulang, perencana pengingat,
                            interpreter chat, roster
  data/                     SQLite (skema, repository, pemicu, chat),
                            cadangan terenkripsi, repository memori untuk test
  platform/                 notifikasi Android, zona waktu, WorkManager,
                            status optimasi baterai
  presentation/
    theme/                  token desain UI v1.1 + AppTheme
    components/             komponen reusable
    screens/                12 layar UI-01..UI-12 + menu debug
test/                       unit test domain/data + widget test
test_screenshots/           generator screenshot A26
```

Layar tidak berisi logika palsu. Semua tindakan (selesai, tunda, hapus, simpan, impor) memanggil `AgendaRepository`. Aplikasi memakai `SqliteAgendaRepository`; setiap perubahan data memicu `ReminderService`, yang menyelaraskan alarm Android dengan database secara idempoten (ID notifikasi stabil per kemunculan, tanpa alarm ganda).

## Peta layar

| ID | Layar | Cara membuka |
|---|---|---|
| UI-01 | Beranda | Dock → Beranda |
| UI-02 | Chat asisten | Tombol chat melayang, atau Pengaturan → Buka Asisten |
| UI-03 | Agenda | Dock → Agenda |
| UI-04 | Detail | Ketuk kegiatan mana pun |
| UI-05 | Tambah/edit | "+ Pengingat", "Tambah", "Ubah pengingat", atau "Ubah" di draf chat |
| UI-06 | Pengaturan | Dock → Pengaturan |
| UI-07–10 | Impor pilih/periksa/hasil/kelompok | Agenda → Impor |
| UI-11 | Model lokal | Pengaturan → Model lokal |
| UI-12 | Kesiapan pengingat | Pengaturan → Kesiapan pengingat |
| — | Cadangkan dan pulihkan | Pengaturan → Cadangkan dan pulihkan |
| — | Alat pengembang (isi data contoh, simulasi keadaan layar) | Pengaturan → Alat pengembang |

Contoh untuk dicoba di chat: `Besok jam 8 ingatkan inspeksi SP 21`. Asisten akan bertanya "Jam 8 pagi atau malam?", lalu menampilkan draf. Kegiatan baru masuk agenda setelah **Simpan** ditekan.

## Daftar simulasi dan yang belum terintegrasi

| Bagian | Keadaan Tahap B |
|---|---|
| Penyimpanan agenda | **Nyata.** SQLite di perangkat; tetap setelah aplikasi ditutup, HP dinyalakan ulang, atau update. Agenda awal kosong; data contoh bisa diisi dari Alat pengembang. |
| Notifikasi/alarm | **Nyata.** Jendela 30 hari, presisi bila izin "Alarm & pengingat" aktif. Dipasang ulang setelah boot/update; penyelarasan berkala tiap 3 jam di latar. |
| Selesai / Tunda | **Nyata**, dari aplikasi dan dari tombol notifikasi (meminta buka kunci). |
| Izin dan Kesiapan pengingat | **Nyata.** Status izin notifikasi, alarm presisi, optimasi baterai dibaca dari Android. |
| Cadangan/pulihkan | **Nyata.** File `.ppbak` terenkripsi kata sandi (PBKDF2 + AES-256-GCM) lewat pemilih file Android. |
| Riwayat chat | **Nyata** (tersimpan lokal, bisa dihapus tanpa menghapus agenda). |
| Chat | Pengenal pola untuk perintah jelas; kalimat bebas diteruskan ke model lokal bila aktif (usulan JSON divalidasi aplikasi, lalu draf dikonfirmasi). Ubah/batal/selesai/tunda lewat chat belum ada. |
| Model lokal | **Nyata (Tahap D):** Pengaturan → AI Lokal, katalog Qwen3-0.6B / 1.7B / 4B-Instruct-2507 (GGUF Q4_K_M, revisi Hugging Face dikunci, SHA-256 dicek), unduh atas tindakan pengguna, satu model dimuat (llama.cpp lewat llamadart, CPU), berjalan dalam mode pesawat. Izin internet hanya untuk unduhan model. |
| Impor | **Nyata untuk XLSX, CSV, ICS** lewat pemilih file Android: tabel atau roster mendatar (nama target wajib, arti kode shift dari pengguna, preset), encoding/pemisah CSV, ICS dengan zona/RRULE/EXDATE/RECURRENCE-ID. Pratinjau dengan duplikat, berubah, bermasalah; file identik dikenali; pembaruan kelompok dengan diff. Formula dan makro tidak dijalankan. **PDF teks** disusun ulang jadi tabel per halaman; **PDF scan dan foto** dibaca OCR Tesseract di HP (data bahasa `ind`+`eng` dibawa di aplikasi), foto bisa diputar dan dipotong, hasil OCR wajib ditinjau (tidak tercentang otomatis), sumber bisa dilihat berdampingan. **Kalender bulanan** (mis. kalender pendidikan PDF) dikenali otomatis: isi kotak tanggal jadi kegiatan, tulisan melebar = beberapa hari, kotak merah ditandai, daftar di samping tidak dicentang otomatis. Template jadwal siap-impor: [docs/template/](docs/template/). File contoh `jadwal_shift_contoh.xlsx` tetap tersedia. |
| Layar kunci | Isi disembunyikan dengan visibilitas privat Android: tampil teks sistem ("konten disembunyikan"), bukan "Ada pengingat kegiatan". |
| Widget layar utama | Belum ada (tahap kecil setelah Tahap B). |
| Backup cloud Android | Dinonaktifkan di manifest (`allowBackup=false`, aturan ekstraksi data). Tidak ada izin internet. |

## Pengujian

- Unit test: aturan ulang (tanggal 31, 29 Februari), interpreter chat (klarifikasi jam 8), validasi, bentrok, roster/duplikat, dan kontras warna ≥ 4,5:1.
- Repository: test kontrak yang sama untuk versi memori dan SQLite (selesai idempoten, tunda, hapus/ubah rangkaian, impor atomik, batal kelompok), ditambah data tetap setelah database dibuka ulang, horizon bergulir, migrasi, dan penolakan database versi lebih baru.
- Pengingat: perencana (jendela, batas, seharian, tunda, ID stabil) dan penyelarasan dengan notifikasi palsu (tanpa alarm ganda, selesai membatalkan, tunda memindah, izin ditolak, alarm tidak presisi, perubahan zona, ringkasan terlewat).
- Cadangan: pulih penuh, kata sandi salah, file rusak, versi lebih baru, waktu PBKDF2 600.000 iterasi.
- Impor: pemeriksaan file, pembaca XLSX (formula tidak dijalankan), CSV (BOM, Latin-1, pemisah), tanggal/jam Indonesia dan ambigu, roster, tabel, ICS (zona, RRULE, EXDATE, RECURRENCE-ID, COUNT), duplikat/pembaruan, migrasi DB v1→v2, sesi impor menyeluruh dengan SQLite, dan beban 2.000 kandidat. File contoh dibuat ulang dengan `python tool/make_import_fixtures.py`.
- Widget test: navigasi dan dock, back Android, geser/tempel/simpan tombol chat dan tindakan TalkBack, alur draf chat (tidak ada data sebelum Simpan), form (validasi, keluar dari form yang diubah, waktu lewat, bentrok), impor, menu simulasi, teks 200% di semua layar, pedoman area sentuh 48 dp.
- Emulator Android 16: notifikasi terjadwal dan tombolnya dicoba (lihat laporan PR). **Belum diuji di HP**; uji di Samsung Galaxy A26 dilakukan pemilik produk dengan ceklis Tahap B.

## Rilis

Saat APK final, nama paket `com.antech.jarvis` didaftarkan di akun Android Developer milik pemilik produk. Pendaftaran ini memerlukan APK rilis yang ditandatangani dengan kunci rilis. Kunci rilis tidak boleh di-commit.
