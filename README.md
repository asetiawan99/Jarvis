# Jarvis — Pengingat Pribadi

Aplikasi Android pribadi (Flutter, offline) untuk mengelola kegiatan pribadi, kuliah, dan pekerjaan lewat agenda dan chat.

> **Status: Tahap A (prototipe UI).** Semua layar dan navigasi bisa dicoba dengan **data contoh**. Aplikasi ini **belum** menyimpan data secara permanen, belum mengirim notifikasi atau alarm, dan belum memakai model AI. Lihat [Daftar simulasi](#daftar-simulasi-dan-yang-belum-terintegrasi).

- PRD: [docs/PRD_Pengingat_Pribadi_Android_v1.0.md](docs/PRD_Pengingat_Pribadi_Android_v1.0.md)
- Rencana Tahap A: [docs/RENCANA_TAHAP_A.md](docs/RENCANA_TAHAP_A.md)
- Mockup UI v1.1: [docs/mockup/ui-v1.1.png](docs/mockup/ui-v1.1.png)
- Screenshot ukuran Galaxy A26: [docs/screenshots/](docs/screenshots/)
- Ceklis uji manual di HP: [docs/CEKLIS_UJI_TAHAP_A.md](docs/CEKLIS_UJI_TAHAP_A.md)

| Identitas | Nilai |
|---|---|
| Application ID | `com.antech.jarvis` |
| Nama tampil | Pengingat Pribadi |
| Flutter / Dart | **3.47.4** stable / 3.13.3 (dikunci di `pubspec.yaml`) |
| Min SDK / compile SDK | 24 / 36 (bawaan Flutter; final di Tahap B) |

## Menjalankan

Persiapan: Flutter 3.47.4, Android SDK 36, dan JDK 17 atau lebih baru.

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

Hasilnya ada di `docs/screenshots/`. Ini render dari widget test dengan jam tetap (Jumat, 27 November 2026, 07.00) dan data contoh, **bukan** tangkapan layar dari HP.

### APK debug

```powershell
flutter build apk --debug
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

### Lewat Docker (Linux, bisa diulang)

Image dibangun dari Flutter 3.47.4 dan Android SDK 36. Build gagal bila format, analyze, test, atau build APK gagal.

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
  app/                      AppScope, rute, ChatController, simulasi keadaan
  domain/                   model, aturan waktu/ulang, interpreter chat, roster
  data/                     repository DATA CONTOH (memori), SettingsStore
  presentation/
    theme/                  token desain UI v1.1 + AppTheme
    components/             komponen reusable
    screens/                12 layar UI-01..UI-12 + menu debug
test/                       unit test domain/data + widget test
test_screenshots/           generator screenshot A26
```

Layar tidak berisi logika palsu. Semua tindakan (selesai, tunda, hapus, simpan, impor) memanggil `AgendaRepository`. Di Tahap B, `SampleAgendaRepository` diganti SQLite tanpa mengubah layar.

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
| — | Simulasi keadaan layar | Pengaturan → Simulasi keadaan layar |

Contoh untuk dicoba di chat: `Besok jam 8 ingatkan inspeksi SP 21`. Asisten akan bertanya "Jam 8 pagi atau malam?", lalu menampilkan draf. Kegiatan baru masuk agenda setelah **Simpan** ditekan.

## Daftar simulasi dan yang belum terintegrasi

| Bagian | Keadaan Tahap A |
|---|---|
| Penyimpanan agenda | Data contoh di memori. **Semua perubahan hilang saat aplikasi ditutup.** SQLite masuk Tahap B. |
| Notifikasi/alarm | Belum ada. "Tunda" dan "Selesai" hanya mengubah data contoh. Layar Kesiapan menampilkan "Belum diperiksa", tanpa status izin palsu. |
| Chat | Pengenal pola sederhana (bukan model AI). Baru memahami buat pengingat dan lihat agenda dengan tanggal/jam eksplisit. |
| Model lokal | Belum ada. Keadaan memuat/siap/gagal hanya bisa dilihat lewat menu simulasi dan diberi label "simulasi". |
| Impor | Tidak membuka pemilih file dan tidak membaca file. Memakai roster contoh `jadwal_shift_contoh.xlsx`. Commit dan pembatalan kelompok berjalan di data contoh. |
| Cadangan/pulihkan | Dinonaktifkan (Tahap B). |
| Zona waktu | Menampilkan singkatan zona dari sistem (mis. WITA). ID IANA dibaca di Tahap B. |
| Yang benar-benar tersimpan | Nama tampilan, posisi tombol chat, petunjuk pertama kali, dan pilihan privasi layar kunci (SharedPreferences). |
| Backup cloud Android | Dinonaktifkan di manifest (`allowBackup=false`, aturan ekstraksi data). |

## Pengujian

- Unit test: aturan ulang (tanggal 31, 29 Februari), interpreter chat (klarifikasi jam 8), validasi, bentrok, roster/duplikat, repository (selesai idempoten, tunda, hapus/ubah rangkaian, impor atomik, batal kelompok), dan kontras warna ≥ 4,5:1.
- Widget test: navigasi dan dock, back Android, geser/tempel/simpan tombol chat dan tindakan TalkBack, alur draf chat (tidak ada data sebelum Simpan), form (validasi, keluar dari form yang diubah, waktu lewat, bentrok), impor, menu simulasi, teks 200% di semua layar, pedoman area sentuh 48 dp.
- **Belum diuji di HP.** Uji di Samsung Galaxy A26 dilakukan pemilik produk.

## Rilis

Saat APK final, nama paket `com.antech.jarvis` didaftarkan di akun Android Developer milik pemilik produk. Pendaftaran ini memerlukan APK rilis yang ditandatangani dengan kunci rilis. Kunci rilis tidak boleh di-commit.
