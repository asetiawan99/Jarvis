# Rencana Tahap D — Asisten lokal

Status: **Tahap D selesai dikerjakan 29 November 2026** (menunggu uji Galaxy A26): AI Lokal (katalog, unduh, impor file, verifikasi, ganti model), chat ubah/batal/selesai/tunda + konteks, gerbang 100 perintah, widget layar utama, merek RITME, dan persiapan rilis bertanda tangan. APK rilis dibuat setelah pemilik produk membuat kunci rilis (`docs/RILIS.md`).

Lingkup PRD (§3, §11, §12): pengenal pola, konteks singkat, integrasi model lokal, validasi hasil; gerbang kualitas dan kinerja lulus di Galaxy A26.

## Keputusan pengguna (29 November 2026)

- "Mulai" Tahap D dengan rekomendasi: mesin llama.cpp lewat penghubung Flutter, Qwen3-0.6B sebagai kandidat awal, branch `claude/tahap-d` dari Tahap C.
- Izin mengunduh Qwen3-0.6B untuk uji (laptop dan emulator).
- Permintaan lanjutan: **Pengaturan → AI Lokal** dengan katalog tiga model (Ringan 0.6B — rekomendasi A26; Menengah 1.7B; Lanjutan 4B-Instruct-2507 — eksperimental), unduh di aplikasi atas tindakan pengguna, verifikasi ukuran + SHA-256, beberapa model tersimpan, satu dimuat, pergantian dengan pemulihan, semua berjalan offline setelah terpasang.
- Konsekuensi: APK kini memuat izin `INTERNET` **hanya** untuk unduhan model atas tindakan pengguna. Agenda, chat, dan OCR tetap tidak mengirim data.

### Keputusan lanjutan (29 November 2026)

- Merek **RITME** (Reminder Tanggal dan Manajemen Event, Permata Hati): logo **Poros** (hijau tua #144B45, ivory #F6F5F0) menggantikan paket Prisma; nama di layar HP "RITME".
- **Application ID `com.antech.ritme`** (sebelumnya `com.antech.jarvis`, belum pernah didaftarkan). Aplikasi lama di HP uji adalah aplikasi terpisah.
- Warna seluruh UI diselaraskan dengan logo.
- Distribusi **sideload**; nama paket didaftarkan di **Android Developer Console** (verifikasi developer Android). Lihat `docs/RILIS.md`.
- Widget layar utama dikerjakan di Tahap D.

## Mesin inferensi (D0)

| Paket | Versi | Lisensi | Catatan |
|---|---|---|---|
| llamadart | 0.23.0 (dikunci; rilis hampir harian) | MIT | llama.cpp lewat FFI; inferensi di isolate; output JSON dibatasi skema (GBNF); `cancelGeneration`, `unloadModel` |
| llamadart-native | v1.1.0-1 (dipasang build hook) | MIT | Biner siap pakai android-arm64 (HP) dan android-x64 (emulator), dicek sha256 oleh hook; tidak perlu kompiler C di laptop |

Pembanding yang tidak dipilih: `llama_flutter_android` (MIT, Android saja, tanpa output terstruktur), `llama_cpp_dart` 0.9 (masih prarilis, arm64 saja sehingga tidak bisa diuji di emulator x86_64).

## Katalog model (diverifikasi 29 Nov 2026)

Semua dari Hugging Face pada **commit terkunci** (`/resolve/<commit>/<file>`). Ukuran dan SHA-256 dari metadata LFS revisi itu; kepala GGUF dibaca (Range 6 MB pertama): GGUF v3, arsitektur `qwen3`, file_type 15 (Q4_K_M). Lisensi model asal Qwen: Apache-2.0.

| Tingkat | Model | Penyedia GGUF | Revisi | File | Ukuran (byte) | SHA-256 |
|---|---|---|---|---|---|---|
| Ringan (rekomendasi A26) | Qwen3-0.6B | lmstudio-community/Qwen3-0.6B-GGUF | 3334d820ab76 | Qwen3-0.6B-Q4_K_M.gguf | 484.219.808 (484 MB) | cd47557a…a61b548 |
| Menengah | Qwen3-1.7B | ggml-org/Qwen3-1.7B-GGUF | daeb8e2d528a | Qwen3-1.7B-Q4_K_M.gguf | 1.282.439.264 (1,28 GB) | d2387ca2…c9bc7b5 |
| Lanjutan (eksperimental) | Qwen3-4B-Instruct-2507 | lmstudio-community/Qwen3-4B-Instruct-2507-GGUF | 4edb920b6f14 | Qwen3-4B-Instruct-2507-Q4_K_M.gguf | 2.497.280.448 (2,50 GB) | 8cdb57cb…782641fc |

Catatan: permintaan menyebut "sekitar 2,6 GB" untuk 4B; file 4-bit Q4_K_M yang dipilih 2,50 GB (Q4_1 2,60 GB tidak dipilih karena kualitas/ukuran Q4_K_M lebih baik). SHA-256 lengkap ada di `lib/domain/ai/model_catalog.dart` dan di layar "Detail file".

## Rancangan AI Lokal

- **Katalog** (`lib/domain/ai/model_catalog.dart`): entri dengan `verified`; yang belum terverifikasi tampil "Belum tersedia" dan unduhannya mati.
- **Pengelola** (`lib/app/local_ai_controller.dart`): status per model (belum terpasang, mengunduh, memeriksa, terpasang, gagal, belum tersedia), model aktif, status runtime (tidak ada, dimuat saat dipakai, memuat, siap, gagal).
  - Unduh hanya dari tombol; cek ruang kosong (ukuran sisa + 64 MB cadangan) sebelum mulai; file sementara `.part`; progres; "Batalkan" menghapus file sementara; koneksi putus menyimpan sisa dan "Coba lagi" melanjutkan (HTTP Range); ukuran lalu SHA-256 dicek sebelum file diganti nama menjadi file model.
  - Aktifkan: verifikasi file (ukuran; SHA-256 diulang bila file berubah sejak terakhir diverifikasi), lepas model lama, muat model baru; pilihan disimpan **hanya** bila berhasil dimuat. Gagal → model sebelumnya dimuat ulang; bila itu juga gagal → status "Gagal dimuat", chat memakai pola/formulir.
  - Inferensi yang sedang berjalan dibatalkan dengan aman sebelum ganti/hapus model.
  - Hapus model aktif: dilepas, pilihan dikosongkan, file dihapus; agenda dan riwayat chat tidak tersentuh.
  - Dibuka ulang: model aktif dipulihkan dari preferensi (dimuat saat chat pertama kali membutuhkannya); bila file hilang, pilihan dikosongkan dengan pesan.
- **Platform**: file model di folder internal aplikasi (`ApplicationSupport/models`, di luar APK, tidak ikut cadangan Android); ruang kosong (`StatFs`) dan SHA-256 (`MessageDigest`, thread latar) lewat kanal Android; unduhan `HttpClient` dengan Range, batal, dan batas macet 45 detik; runtime `LlamadartRuntime` (konteks 2048, CPU).
- **Chat** (`lib/app/chat_controller.dart`, `lib/domain/ai/model_command.dart`): pola dipakai langsung untuk perintah jelas (lihat agenda, atau kata perintah + tanggal + jam); kalimat lain diteruskan ke model aktif. Model hanya mengisi JSON terbatas (`intent` create/query/unknown, `title`, ungkapan `date`/`time` yang DISALIN, `category`); aplikasi menolak JSON tidak sah, membuang ungkapan waktu yang tidak tertulis di pesan pengguna, menghitung tanggal relatif sendiri, dan tetap menanyakan "jam 8 pagi atau malam?". Hasilnya draf yang wajib dikonfirmasi. Batas 20 detik → dihentikan dan formulir ditawarkan; tombol Batal menghentikan model.

## Hasil uji (29 Nov 2026)

**Test otomatis** (`flutter test`, 219 lulus): unduh berhasil; koneksi putus lalu "Coba lagi" melanjutkan; tersendat dengan kemajuan lanjut otomatis; ruang tidak cukup; checksum salah; dibatalkan; katalog belum terverifikasi; ganti berhasil; model baru gagal dimuat → kembali ke model lama; pemulihan juga gagal → status jelas; file berubah → SHA-256 diulang; hapus model aktif; pilihan dipulihkan setelah dibuka ulang; batas waktu, batal, ganti saat inferensi; chat: usulan model jadi draf, riwayat dan agenda tetap setelah ganti/hapus model, model mengarang waktu → ditanyakan; pengunduh HTTP (server loopback): lanjut dengan Range, server tanpa Range, batal, HTTP 404; template dan katalog.

**Laptop** (`dart run tool/ai_smoke.dart`, runtime dan prompt sama dengan aplikasi, Qwen3-0.6B Q4_K_M, CPU): muat 1,2–1,6 detik; 12 kalimat contoh p50 1,6 detik, p95 4,1 detik; 10 dari 12 menghasilkan draf/pertanyaan yang benar (1 judul "Depan kuliah basis data" dari "senin depan …"; "aku mau olahraga" ditanya tanggal).

**Emulator** (Android 16 x86_64, 4 core, bukan HP):
- Unduh 484 MB di aplikasi dengan progres; mode pesawat di tengah unduhan → "Unduhan terhenti… melanjutkan dari 39 MB"; Coba lagi melanjutkan dari 39 MB; aplikasi dipasang ulang → "Unduhan terhenti di 72 MB / Lanjutkan unduhan" lalu selesai; SHA-256 di HP cocok → "Terpasang · terverifikasi".
- Mode pesawat: Aktifkan → "Aktif · siap" (< 48 detik termasuk antarmuka); PSS aplikasi ±1,1 GB dengan model dimuat.
- Chat mode pesawat: pesan pertama setelah muat **melewati batas 20 detik** (dihentikan, formulir ditawarkan — jalur kegagalan bekerja); pesan kedua "nanti malam jam 8 nonton bareng teman" → draf "Nonton bareng teman" hari ini 20.00, label "Usulan dari model lokal".
- Dibuka ulang → model aktif tetap terpilih ("dimuat saat chat dipakai").
- Hapus model aktif → folder model kosong, status "Pola dan formulir", banner chat berganti, riwayat chat utuh; pengingat dibuat lewat pola dan **notifikasi muncul tepat waktu dalam mode pesawat**.
- Tidak diuji di emulator: pergantian antar dua model terpasang (1,28 GB + 2,50 GB terlalu besar untuk diunduh di sesi ini; diuji dengan test otomatis), ruang tidak cukup dan checksum salah (test otomatis).

**Galaxy A26: tertunda** (waktu muat pertama, waktu sampai draf, RAM, stabilitas) — lihat `docs/CEKLIS_UJI_TAHAP_D.md`.

## Chat: tindakan atas kegiatan dan konteks

- `lib/domain/chat_actions.dart`: kata kerja ubah/pindah/geser/undur/majukan, batalkan/hapus/"nggak jadi", tandai selesai/"sudah selesai", tunda N menit/jam/sejam; target dari judul + tanggal; waktu baru setelah "jadi/ke".
- Konteks: "yang tadi/itu" = kegiatan terakhir dibicarakan; lebih dari satu cocok = pilihan; rangkaian berulang diringkas ke kemunculan terdekat.
- Kartu tindakan: "Jalankan"/"Jangan"; ubah menampilkan jadwal lama; ubah/batal rangkaian memilih "Kemunculan ini" atau "Rangkaian (N)"; jam ambigu ditanyakan.
- Model **tidak** dipakai untuk tindakan: saat jenis tindakan dimasukkan ke skema, Qwen3-0.6B mengira pembuatan pengingat sebagai "edit" (gerbang turun ke 81% dengan 5 tebakan). Tindakan ditangani pola secara pasti.

## Gerbang 100 perintah (PRD §12)

`lib/domain/ai/assistant_gate.dart`: 40 buat lengkap, 15 kurang informasi/ambigu, 15 lihat agenda, 20 tindakan, 10 di luar lingkup; tanggal acuan Sabtu 28 Nov 2026 09.00. Rencana sama dengan chat (pola → model bila pola tidak yakin → validasi).

| Jalur | Kasus lengkap benar | Tebakan | Waktu model |
|---|---|---|---|
| Pola saja (`flutter test`) | 75/75 | 0 | — |
| Qwen3-0.6B, laptop (`tool/ai_gate.dart`) | 75/75 | 0 | 58 panggilan; p50 1,8 dtk, p95 2,7 dtk |
| Qwen3-0.6B, emulator x86_64 4 core, mode pesawat (Alat pengembang) | 75/75 | 0 | 58 panggilan, 1 lewat batas 20 dtk; p50 4,9 dtk, **p95 16,6 dtk**; RAM aplikasi ±1,09 GB |

Catatan jujur: 100 perintah disusun bersamaan dengan pengenal pola, jadi bukan uji independen. Target waktu PRD (p95 ≤ 5 dtk) **belum tercapai di emulator**; ukuran sebenarnya harus diambil di Galaxy A26 (panel uji di Alat pengembang).

## Impor file model, pemanasan

- Impor GGUF dari HP: disalin lewat stream, diterima hanya bila ukuran + SHA-256 sama dengan katalog. Emulator, mode pesawat: 484 MB terpasang ±71 dtk.
- Pemanasan setelah model aktif dan saat layar chat dibuka; mengalah pada pesan pengguna.

## Widget "RITME · Berikutnya"

Kegiatan terdekat + tiga sesudahnya; ketuk membuka RITME. Isi ditulis aplikasi setiap penyelarasan pengingat; widget memilih sendiri yang belum lewat dan memperbarui diri saat kegiatan selesai, ganti hari, jam/zona berubah, atau aplikasi diperbarui. Diuji di emulator (debug dan rilis).

## Revisi setelah uji Galaxy A26 (0.5.1, 29 November 2026)

Keputusan pengguna setelah mencoba APK rilis 0.5.0 di HP; menggantikan PRD bila berbeda.

| No | Temuan di A26 | Perubahan |
|---|---|---|
| 1 | Notifikasi muncul tetapi tanpa suara, padahal izin sudah diberikan | Kanal pengingat baru `pengingat_alarm`: volume dan nada alarm HP (`AudioAttributesUsage.alarm`), kepentingan maksimum, getar tetap. Kanal lama `pengingat_kegiatan` dihapus saat aplikasi dibuka (pengaturan kanal Android tidak bisa diubah). Tombol **Uji suara pengingat** di Kesiapan pengingat. Hasil emulator Android 16: mode normal berbunyi nada alarm; **mode getar hanya bergetar** (Android membisukan suara notifikasi saat mode getar, juga yang memakai volume alarm). Perilaku One UI di A26 belum diuji. PRD §10 semula: mengikuti pengaturan notifikasi. |
| 1b | Ditemukan saat verifikasi emulator | "Gagal memuat data" di Agenda tak lama setelah aplikasi dibuka: tugas latar WorkManager membuka database dengan *single instance* (koneksi dibagi per path dalam satu proses) lalu menutupnya, sehingga database aplikasi ikut tertutup (`database_closed`). Bug sejak Tahap B. Tugas latar kini memakai koneksi sendiri; `RepoQuery` mencatat galat ke logcat. |
| 2 | Simbol Offline tidak perlu | Chip Offline dihapus dari Beranda dan Chat (PRD UI-02). Aplikasi tetap offline. |
| 3 | Tombol chat cukup di Beranda | Tombol chat melayang hanya di Beranda; Asisten tetap bisa dibuka dari Pengaturan. |
| 4 | Pindah bulan harus lewat panah | Geser kiri = bulan berikutnya, geser kanan = bulan sebelumnya, di bagian mana pun pada kalender. Panah tetap ada. |

## Versi 0.6.0: kategori, alarm, Beranda (30 November 2026)

Keputusan pengguna setelah diskusi; menggantikan PRD bila berbeda.

| No | Permintaan | Hasil |
|---|---|---|
| 1 | Kategori baru, bisa ditambah/diubah sendiri | Tabel `categories` (skema v3). 9 bawaan; Pribadi/Kuliah/Pekerjaan tetap, kegiatan lama tidak dipindah. Pengaturan → Kategori: tambah, ubah nama/warna/ikon/kata kunci/jenis pengingat bawaan, urutkan, hapus (kegiatan dipindah ke kategori pilihan). Cadangan membawa kategori. |
| 2 | Alarm berbunyi walau HP senyap | Kegiatan berjenis Alarm dijadwalkan `setAlarmClock`; `AlarmService` memutar nada alarm HP lewat volume alarm + getar, layar alarm penuh (Matikan, Tunda 5, Tunda 10), maks. 10 menit lalu "Alarm tidak dimatikan". Dipasang ulang setelah boot/pembaruan. Tunda dicatat ke agenda saat aplikasi dibuka. Izin "notifikasi layar penuh" dan tombol Uji alarm di Kesiapan pengingat. |
| 3 | Warna per kategori | Palet 12 warna; titik kalender (maks. 4), label, filter, formulir, widget. |
| 4 | Hilangkan strip 7 hari di Beranda | Beranda: kegiatan berikutnya, Terlewat, Hari ini, Besok (bisa dilipat), Tambah pengingat. |
| 5 | Arti "Seharian" | Diganti "Tanpa jam" (kegiatan tanpa jam; tidak membunyikan pengingat). |
| 6 | 1000 perintah uji | 100 asli + variasi sistematis (`lib/domain/ai/gate_variations.dart`) = 1042. Pola saja: 848/848 kasus lengkap benar, 0 tebakan dari 194 kasus kurang informasi. Pengenal pola kini memahami `bsk`, `jm`, `pkl`, `19:00`, dan jam dua digit bermenit (`07.30`) sebagai format 24 jam. Panel HP: contoh tetap 200. Templat `docs/template/contoh_kalimat.xlsx` dan Alat pengembang → Ekspor kalimat chat. |

Catatan jujur: variasi disusun pembuat pengenal pola, jadi bukan uji independen; kalimat asli pengguna akan menjadi kelompok uji tersendiri. Keterbatasan alarm: tugas latar tidak bisa memasang alarm native (dipasang saat aplikasi dibuka, horizon 30 hari); setelah "Paksa berhenti" semua alarm mati sampai RITME dibuka.

### 0.6.1 (4 Desember 2026, dari uji A26)

- Kalender Agenda: **satu titik per kegiatan** dengan warna kategorinya, urut jam; maksimal 3 titik lalu "+". Sebelumnya satu titik per kategori, sehingga jumlah kegiatan tidak terlihat.
- Filter kategori Agenda berwarna tegas: belum dipilih = latar lembut + tepi dan teks warna kategori; dipilih = latar warna gelap kategori, teks putih, centang. Label kategori di daftar diberi tepi warna kategori. Kontras seluruh palet diuji (≥ 4,5:1).
- "Agenda Yayan" dikoreksi menjadi **"Agenda Yayasan"** (kata kunci: yayasan, yys). ID tetap `agenda_yayan`; migrasi skema v4 mengganti nama hanya bila belum diubah pengguna.

## Belum dikerjakan di Tahap D

- Mengubah judul/kategori lewat chat (ubah jadwal saja; judul lewat "Ubah" di kartu atau formulir).
- Model 1.7B dan 4B belum pernah diunduh dan dijalankan (katalog terverifikasi saja).
- Pesan pertama setelah model dimuat lambat di emulator (> 20 detik). Perlu diukur di A26; bila juga lambat: pemanasan model setelah aktif, prompt sistem lebih pendek, atau batas waktu pesan pertama terpisah.
- Uji Galaxy A26 (waktu muat pertama, waktu sampai draf, RAM, stabilitas): **tertunda**, menunggu APK setelah Tahap D.
