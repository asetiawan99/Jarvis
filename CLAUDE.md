# Jarvis — Pengingat Pribadi (Android, Flutter, offline)

Komunikasi dengan pemilik produk (Andi) memakai bahasa Indonesia.

## Dokumen acuan
- PRD: `docs/PRD_Pengingat_Pribadi_Android_v1.0.md`
- Mockup UI v1.1 (4 layar): `docs/mockup/ui-v1.1.png`
- Rencana kerja Tahap A: `docs/RENCANA_TAHAP_A.md`

Urutan acuan (PRD §20): keputusan eksplisit terbaru pengguna → PRD → spesifikasi perilaku/komponen → mockup → data contoh. Jika mockup berbeda dengan aturan tertulis, ikuti PRD.

## Aturan kerja yang disepakati
1. Sebelum mengerjakan, jabarkan dulu apa yang akan dikerjakan. Tunggu konfirmasi "mulai" dari pengguna.
2. Setelah selesai, jabarkan hasil kerja: perubahan, cara mencoba, pemeriksaan yang benar-benar dilakukan, keterbatasan, kriteria yang belum lulus.
3. Jika ada ketidaksesuaian, pengguna meminta revisi, lalu kembali ke langkah 1.

## Keputusan yang sudah diambil
- Framework: Flutter/Dart. Proyek Flutter di root repo ini.
- Jalur desain: langsung Flutter dari PRD + mockup (tanpa Figma).
- Tahap saat ini: Tahap A (UI/UX) saja. Tanpa backend, akun, API AI, atau model besar.
- Pengujian: coba via Docker dulu, lalu build APK. Uji di HP Samsung Galaxy A26 dilakukan pengguna; jangan mengklaim sudah diuji di HP jika hanya emulator/container.
- Application ID: berbasis nama ANtech (usulan `com.antech.pengingatpribadi`, menunggu konfirmasi).
