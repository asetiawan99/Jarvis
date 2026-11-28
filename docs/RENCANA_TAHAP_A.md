# Rencana Tahap A — UI/UX

Status: **A0–A12 dikerjakan (28 November 2026); menunggu uji pengguna di Galaxy A26.** Rincian hasil, cara mencoba, dan keterbatasan ada di README.

## Daftar task

| # | Task | Hasil |
|---|---|---|
| A0 | Setup: cek/pasang Flutter, buat proyek Flutter di root repo, application ID, lint, struktur `presentation / domain / data`, README | Proyek kosong yang bisa dijalankan |
| A1 | Token desain dan tema: warna PRD §5, tipografi, spasi 4/8, radius 20–24, bayangan; cek kontras teks charcoal ≥ 4,5:1 | `AppTheme` dan file token |
| A2 | Model domain dan data contoh: Event, Occurrence, kategori, status, draf tindakan; repository data contoh di balik interface (diganti SQLite di Tahap B), berlabel "Data contoh" | Layer domain/data terpisah dari widget |
| A3 | Komponen reusable: floating dock, tombol chat yang bisa digeser, strip minggu, kartu kegiatan berikutnya, baris agenda, chip kategori/status, bubble chat, kartu draf, composer, field form, dialog konfirmasi, stepper impor, tampilan loading/kosong/gagal | Folder komponen |
| A4 | Navigasi: dock Beranda/Agenda/Pengaturan; dock disembunyikan di chat/form/detail/impor; back Android; peringatan keluar dari draf yang sudah diubah | Router |
| A5 | 4 layar sesuai mockup: UI-01 Beranda, UI-02 Chat, UI-03 Agenda, UI-04 Detail | Mirip mockup |
| A6 | 8 layar tanpa mockup: UI-05 Tambah/Edit, UI-06 Pengaturan, UI-07–10 Impor, UI-11 Model lokal, UI-12 Kesiapan pengingat; mengikuti gaya mockup | 12 layar lengkap |
| A7 | Keadaan layar: loading/kosong/data/gagal tiap layar; snackbar; tanpa indikator izin/model palsu | Bisa diganti lewat menu debug |
| A8 | Tombol chat melayang: tahan+geser, menempel tepi kiri/kanan, posisi tersimpan, reset, petunjuk pertama kali, aksi pindah untuk TalkBack | Sesuai PRD §6 |
| A9 | Aksesibilitas: sentuh 48dp, teks 200%, label TalkBack, safe area, keyboard, kurangi animasi | — |
| A10 | Verifikasi: `dart format`, `flutter analyze`, widget test (navigasi, drag chat, draf), screenshot ukuran A26 (1080×2340) | Hasil tes + screenshot |
| A11 | Coba via Docker, lalu build APK debug | APK untuk dicoba |
| A12 | Laporan hasil + push; README cara build/run dan daftar simulasi | Laporan |

## Perbedaan mockup vs PRD (ikut PRD)
- Chat "Besok jam 8": mockup langsung 08.00. PRD §11 mewajibkan klarifikasi pagi/malam. Alur contoh: tanya "Jam 8 pagi atau malam?", baru tampil kartu draf.
- Agenda hari ini di Beranda: mockup hanya titik warna. PRD minta warna kategori disertai nama/ikon → tambah chip/ikon kecil.
- Selain itu ikut mockup: chip "Offline", label "Asisten" di samping tombol chat, banner "Isi disembunyikan di layar kunci", minggu mulai Senin.

## Keputusan atas pertanyaan terbuka (28 November 2026)
1. Application ID **`com.antech.jarvis`**; nama tampil **"Pengingat Pribadi"**.
2. Flutter **3.47.4 stable** / Dart **3.13.3** (hasil `flutter --version` di Lenovo LOQ 15IAX9). Dikunci di README dan `pubspec.yaml` (`sdk: ^3.13.3`); image Docker memakai versi yang sama.
3. Min SDK memakai bawaan Flutter 3.47.4 (**minSdk 24**, compileSdk 36) selama Tahap A; nilai final ditetapkan di Tahap B.

Tidak ada pertanyaan terbuka tersisa untuk Tahap A.
