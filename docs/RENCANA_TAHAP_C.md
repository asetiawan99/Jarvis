# Rencana Tahap C — Impor multiformat

Status: **C-1 (XLSX, CSV, ICS) dikerjakan 28 November 2026; menunggu uji pengguna** dengan [CEKLIS_UJI_TAHAP_C1.md](CEKLIS_UJI_TAHAP_C1.md). **C-2 (PDF teks, PDF scan, foto/OCR) belum dimulai.**

Lingkup (PRD §3, §13, §14): XLSX, CSV, ICS, PDF teks, PDF scan, JPG/JPEG/PNG; pemeriksaan, duplikat, pembaruan, dan pembatalan kelompok.

## Keputusan pengguna (28 November 2026)

- PR #1 (Tahap A) dan PR #2 (Tahap B) di-merge ke `main` atas permintaan pengguna. Tahap C dibuat dari `main`.
- Tahap C dibagi dua dengan jeda uji: **C-1** (fondasi, XLSX, CSV, ICS, pemetaan shift, duplikat, pembaruan) lalu **C-2** (PDF dan foto).
- OCR di C-2: Google ML Kit (lokal di HP) bila lolos pengecekan privasi; bila ternyata mengirim data penggunaan yang tidak bisa dimatikan, beralih ke Tesseract dan dilaporkan.
- File contoh pribadi menyusul. Bila nanti diberikan (`E:\Project\Jarvis\sampel-pribadi\`), file asli tidak di-commit; test memakai salinan yang disamarkan.
- Widget layar utama tetap ditunda (sesudah Tahap B; urutan dengan C diputuskan pengguna).

## Task C-1

| # | Task | Hasil |
|---|---|---|
| C0 | Paket dan rencana | Bagian "Keputusan teknis" |
| C1 | Fondasi: skema DB v2 (catatan sumber, hash file, preset), migrasi v1→v2 diuji; pembacaan file di isolate dengan dialog Batal | `AgendaDatabase` v2, `ImportSession` |
| C2 | Pilih & cek file: pemilih file Android, batas 20 MB, format dari isi file; XLS lama, XLSM, terenkripsi, HEIC ditolak dengan saran; PDF/foto ditandai "C-2" | `checkImportFile` |
| C3 | XLSX: pembaca sendiri (nilai sel tersimpan, formula tidak dijalankan, tanggal dari format sel); pilih sheet; mode tabel dan roster mendatar (nama target wajib) | `XlsxReader`, `table_import`, `roster_import` |
| C4 | CSV: encoding (otomatis/UTF-8/UTF-16/Latin-1), pemisah (otomatis/koma/titik koma/tab/garis tegak); tanggal ambigu wajib dipilih urutannya; tanggal tanpa tahun wajib dipilih tahunnya | `CsvReader`, `date_text` |
| C5 | ICS: UID, TZID/UTC → zona perangkat (instant sama), RRULE yang didukung editor jadi rangkaian, sisanya (COUNT, BYDAY bernomor, EXDATE, RECURRENCE-ID) diuraikan dalam rentang 1 tahun dengan keterangan; dibatalkan & rusak ditandai | `ics`, `ics_import`, `ics_time` |
| C8 | Pemetaan kode shift oleh pengguna (arti, jam, seharian; shift malam berakhir esok); preset bisa disimpan/dipakai/dihapus; preset contoh S/M/OS/OFF/CUTI | Layar Periksa file |
| C9 | Pratinjau: filter Baru/Mungkin duplikat/Berubah/Tidak berubah/Bermasalah, alasan per baris, perbaiki baris lewat formulir, pengingat massal, batas 2.000 | Layar Pratinjau |
| C10 | File identik → "Abaikan / Periksa"; pembaruan kelompok menampilkan isi lama vs baru, yang hilang dari file, dan yang sudah diedit pengguna; mode "Tambah saja" / "Ganti yang belum selesai"; riwayat selesai tetap; simpan atomik | `classifyCandidates`, `commitImport` |
| C11 | Test per format dengan file contoh terkontrol (`tool/make_import_fixtures.py`), uji beban 2.000 kandidat, emulator | — |

## Keputusan teknis (C0)

| Paket | Versi | Lisensi | Peran |
|---|---|---|---|
| archive | ^4.0.7 | MIT | Membuka ZIP XLSX |
| xml | ^7.0.1 | MIT | Membaca XML XLSX |
| csv | ^8.0.0 | MIT | Mengurai CSV (kutip, pemisah) |
| rrule | ^0.2.18 | Apache-2.0 | Menguraikan RRULE ICS |

- **XLSX dibaca dengan pembaca sendiri**, bukan paket `excel`, karena pembaca sendiri mengambil **nilai tersimpan** sel berformula tanpa menjalankan formula, dan tidak membawa dependensi berat. Makro tidak dibaca.
- **Batas pengaman**: 5.000 baris × 400 kolom per sheet; 2.000 kandidat per sesi (sisanya diberi tahu, bukan dibuang diam-diam).
- **Identitas sumber** (`sourceKey`): ICS = UID (+ RECURRENCE-ID/instance); roster = sheet + nama + tanggal; tabel = sheet + nomor baris.
- **Duplikat**: judul ternormalisasi **dan** waktu sama dengan kegiatan aktif (judul saja tidak cukup). Tidak pernah digabung otomatis; default tidak dicentang.
- **Diedit pengguna**: revisi kegiatan > 1 atau ada perubahan "kemunculan ini". Kegiatan itu tidak diganti tanpa dicentang.
- **Hash file**: SHA-256 isi file disimpan per kelompok.
- **Preset roster** membawa arti kode, pengingat, dan urutan tanggal; struktur baris/kolom tetap dari sheet yang dibuka (tiap file berbeda).
- **Cadangan**: tabel `import_records` dan `import_presets` ikut dicadangkan; cadangan lama (tanpa tabel itu) tetap bisa dipulihkan.

## Hasil uji beban (laptop, test)

2.000 kandidat / 366 hari: baca 0,08 s, susun 0,17 s, simpan 1,4 s. Belum diukur di Galaxy A26.

## Keterbatasan C-1

- Tabel "satu kegiatan per baris" belum mendukung pemetaan kolom tanggal mulai/akhir terpisah untuk kegiatan multi-hari.
- ICS: VTIMEZONE kustom diabaikan; zona dibaca dari TZID memakai database tz (nama gaya Windows yang umum dipetakan). Waktu mengambang dibaca sebagai jam lokal perangkat.
- Rentang ICS dipilih dari tanggal mulai (1 tahun), belum bisa memilih tanggal akhir sendiri.
- Kode roster yang tidak dipetakan selalu bermasalah (tidak ada pilihan "abaikan kode ini" tersendiri; cukup tidak dipetakan).
- Belum diuji dengan file roster/jadwal asli pengguna.
