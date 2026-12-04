# RITME — Reminder Tanggal dan Manajemen Event (Android, Flutter, offline)

Komunikasi dengan pemilik produk (Andi) memakai bahasa Indonesia.

## Dokumen acuan
- PRD: `docs/PRD_Pengingat_Pribadi_Android_v1.0.md`
- Mockup UI v1.1 (4 layar): `docs/mockup/ui-v1.1.png`
- Rencana kerja Tahap A: `docs/RENCANA_TAHAP_A.md`
- Rencana kerja Tahap B (paket, SDK, format cadangan): `docs/RENCANA_TAHAP_B.md`
- Rencana kerja Tahap C (impor): `docs/RENCANA_TAHAP_C.md`
- Rencana kerja Tahap D (asisten lokal): `docs/RENCANA_TAHAP_D.md`

Urutan acuan (PRD §20): keputusan eksplisit terbaru pengguna → PRD → spesifikasi perilaku/komponen → mockup → data contoh. Jika mockup berbeda dengan aturan tertulis, ikuti PRD.

## Aturan kerja yang disepakati
1. Sebelum mengerjakan, jabarkan dulu apa yang akan dikerjakan. Tunggu konfirmasi "mulai" dari pengguna.
2. Setelah selesai, jabarkan hasil kerja: perubahan, cara mencoba, pemeriksaan yang benar-benar dilakukan, keterbatasan, kriteria yang belum lulus.
3. Jika ada ketidaksesuaian, pengguna meminta revisi, lalu kembali ke langkah 1.
4. Satu kata "mulai" berlaku untuk seluruh task tahap yang dijabarkan. Berhenti dan bertanya hanya bila ada keputusan milik pengguna atau kendala teknis.
5. Commit lokal per kelompok task; setiap commit harus "hijau" (`dart format`, `flutter analyze`, `flutter test` lulus).
6. Push hanya setelah laporan selesai DAN disetujui pengguna: push branch kerja, buka Pull Request ke `main`. Jangan merge ke `main` sendiri.
7. Setelah tahap selesai, berhenti. Pengguna mencoba APK di Galaxy A26 lalu memutuskan revisi atau lanjut tahap berikutnya.

## Keputusan yang sudah diambil
- Framework: Flutter/Dart. Proyek Flutter di root repo ini.
- Jalur desain: langsung Flutter dari PRD + mockup (tanpa Figma).
- Tahap A (UI/UX) selesai dan disetujui pengguna (28 Nov 2026).
- Tahap B selesai; PR #1 dan #2 di-merge ke `main` atas permintaan pengguna (28 Nov 2026).
- Tahap D (asisten lokal) berjalan di branch `claude/tahap-d` (dari Tahap C; PR #3 belum di-merge). AI Lokal: llamadart 0.23.0 (llama.cpp, MIT, backend CPU saja via `hooks.user_defines`), katalog Qwen3-0.6B (rekomendasi A26) / 1.7B / 4B-Instruct-2507 (eksperimental) di `lib/domain/ai/model_catalog.dart`, unduh di aplikasi atas tindakan pengguna. Keputusan pengguna 29 Nov 2026: izin `INTERNET` ditambahkan HANYA untuk unduhan model; agenda/chat/OCR tetap tidak mengirim data.
- Tahap C (impor), dibagi C-1 (XLSX, CSV, ICS) dan C-2 (PDF, foto/OCR). OCR C-2: ML Kit tidak lolos cek privasi (telemetri tanpa opt-out), jadi dipakai Tesseract lokal (tessdata_fast `ind`+`eng` di aset). Tanpa backend, akun, atau API AI; model besar tidak dibundel di APK (diunduh pengguna di AI Lokal).
- **Build APK untuk uji HP dilakukan setelah Tahap D saja** (keputusan pengguna 29 Nov 2026). C-1, C-2, dan D diuji di Galaxy A26 bersama setelah Tahap D; sampai saat itu verifikasi lewat test dan emulator.
- File roster/jadwal asli pengguna tidak boleh di-commit; test memakai file contoh fiktif (`tool/make_import_fixtures.py`, `tool/make_pdf_image_fixtures.dart`). Hasil olahan file pribadi disimpan di `E:\Project\Jarvis\sampel-pribadi\` (diabaikan lewat `.git/info/exclude`).
- Impor mendukung kalender bulanan (kalender pendidikan); template jadwal siap-impor ada di `docs/template/` (`tool/make_template.py`).
- Widget layar utama Android: tahap kecil **setelah** Tahap B (keputusan pengguna 28 Nov 2026).
- Revisi uji Galaxy A26 (keputusan pengguna 29 Nov 2026, menggantikan PRD bila berbeda): pengingat berbunyi lewat **kanal alarm** (volume + nada alarm, kanal `pengingat_alarm`; PRD §10 semula "mengikuti pengaturan notifikasi"); chip **Offline dihapus** dari Beranda dan Chat (PRD UI-02); **tombol chat hanya di Beranda** (PRD navigasi: Beranda dan Agenda); kalender Agenda pindah bulan dengan **geser kiri/kanan** di area kalender.
- Versi 0.6.0 (keputusan pengguna 30 Nov 2026, menggantikan PRD bila berbeda): **kategori bisa ditambah/diubah** di Pengaturan → Kategori (9 bawaan: Pribadi, Kuliah, Pekerjaan, Rapat Event, Agenda Yayasan, Rapat Koordinasi, Rapat TU / TPS, Organisasi, Bank; ID stabil, nama/warna/ikon/kata kunci bisa diubah; hapus = pindahkan kegiatan); **warna per kategori** (palet 12); **alarm layar penuh per kegiatan** (Notifikasi/Alarm, bawaan dari kategori; nada alarm lewat volume alarm, juga saat HP senyap; berbunyi sampai Matikan/Tunda, maks. 10 menit lalu notifikasi "Alarm tidak dimatikan"); Beranda **tanpa strip 7 hari**, ada bagian **Besok**; "Seharian" → **"Tanpa jam"**; gerbang asisten ±1000 perintah (HP: contoh 200). AI cloud (Claude/GPT/Gemini/DeepSeek) **ditunda** sampai aplikasi dinyatakan sempurna; dikerjakan bila pengguna memberi kabar.
- Pengujian: coba via Docker dulu, lalu build APK. Uji di HP Samsung Galaxy A26 dilakukan pengguna; jangan mengklaim sudah diuji di HP jika hanya emulator/container.
- Application ID: `com.antech.ritme` (keputusan pengguna 29 Nov 2026; sebelumnya `com.antech.jarvis`). Nama tampil: "RITME". Logo: paket Poros (`docs/brand/`), palet hijau tua #144B45 + ivory #F6F5F0. Jangan ganti ID tanpa keputusan pengguna (mengganti ID = aplikasi baru, data lokal tidak ikut).
- Distribusi: sideload; nama paket didaftarkan pemilik produk di Android Developer Console dengan SHA-256 kunci rilis. Build rilis wajib `android/key.properties` (tidak di-commit); tanpa kunci, build rilis sengaja gagal. Lihat `docs/RILIS.md`.
- Flutter dikunci ke 3.47.4 stable / Dart 3.13.3 (versi di laptop Lenovo LOQ 15IAX9 milik pengguna). pubspec: `sdk: ^3.13.3`.
- Rilis final: nama paket `com.antech.jarvis` didaftarkan di akun Android Developer milik pengguna. Login dan pengiriman formulir dilakukan pengguna sendiri; Claude menyiapkan APK rilis bertanda tangan (kunci rilis, bukan kunci debug) dan memandu langkahnya. Kunci rilis wajib disimpan aman dan tidak di-commit.
- Android SDK (Tahap B): minSdk 26, targetSdk 36, compileSdk 37 (diwajibkan flutter_local_notifications 23). Distribusi sideload: izin `SCHEDULE_EXACT_ALARM` diaktifkan pengguna, bukan `USE_EXACT_ALARM`.
