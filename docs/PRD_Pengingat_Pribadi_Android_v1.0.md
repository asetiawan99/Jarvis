# PRD Pengingat Pribadi Android Versi 1.0

Versi 1.0 • 27 November 2026 • Pemilik produk: Andi • Pelaksana implementasi: Claude Code.

Aplikasi Android pribadi berbasis Flutter untuk mengelola kegiatan pribadi, kuliah, dan pekerjaan melalui agenda dan chat. Pengembangan dimulai dari UI v1.1, kemudian penyimpanan dan pengingat offline, impor multiformat, dan integrasi AI lokal. Dokumen ini menetapkan kebutuhan produk dan kriteria penerimaan; tidak menyatakan fitur sudah dibangun. Keputusan teknis yang belum diuji dicatat terpisah dari keputusan produk.

PRD ini disusun dari keputusan dalam percakapan ini dan menggantikan usulan visual teal serta usulan Kotlin sebagai framework utama. Produk terpisah dari SHE Report.

# 1 Tujuan dan ukuran keberhasilan

Pengguna dapat melihat kegiatan berikutnya, mencatat kegiatan melalui chat atau formulir, mengimpor jadwal satu tahun, menerima notifikasi, menyelesaikan dan menunda pengingat tanpa internet.

Keberhasilan rilis diukur melalui skenario penerimaan: tidak ada pengingat ganda pada pengujian pemulihan, tidak ada perubahan data tanpa konfirmasi yang diwajibkan, seluruh fungsi inti lulus mode pesawat, dan tidak ada pengiriman isi pengguna ke layanan online. Klaim ketepatan waktu dibatasi oleh izin, kondisi perangkat, dan pembatasan sistem Android; aplikasi wajib menjelaskan keadaan pengingat yang terhambat.

Pengujian impor menggunakan jadwal hingga 366 hari dan sedikitnya 2.000 kandidat kegiatan sebagai beban uji awal, bukan janji dukungan file tanpa batas. Semua angka kinerja pada dokumen ini adalah target pengujian, bukan hasil benchmark.

# 2 Pengguna dan perangkat

Satu pengguna di satu HP, tanpa login atau pembagian hak akses. Nama tampilan awal dapat diisi Andi dan diubah lokal. Kategori awal: Pribadi, Kuliah, Pekerjaan.

Perangkat utama yang dikonfirmasi: Samsung Galaxy A26, RAM 8 GB, penyimpanan 256 GB. Galaxy S25 adalah skenario pembanding opsional, bukan pengganti perangkat utama. Versi Android dan One UI perangkat aktual, varian chipset/ABI, serta ruang kosong perlu dicatat saat pengujian. Min SDK dan target SDK belum diputuskan; Claude Code harus memverifikasi kebutuhan platform dan dependency sebelum menetapkan.

Waktu contoh memakai WITA. Implementasi menyimpan zona waktu aktual perangkat; tidak mengunci seluruh pengguna pada WITA.

# 3 Lingkup dan tahapan rilis

| Tahap | Lingkup wajib | Batas penyelesaian |
| --- | --- | --- |
| A UI terlebih dahulu | Sistem desain, seluruh layar, navigasi, chat melayang, data contoh, keadaan kosong/gagal/proses | Prototipe UI dapat dicoba; belum disebut aplikasi pengingat fungsional |
| B Fondasi offline | Database, CRUD, perulangan, alarm/notifikasi, selesai/tunda, privasi, cadangan | Fungsi inti lulus mode pesawat dan pengujian perangkat |
| C Impor | XLSX, CSV, ICS, PDF teks, PDF scan, JPG/JPEG/PNG; pemeriksaan dan pembatalan kelompok | Seluruh jalur impor lulus sampel terkontrol dan kegagalan aman |
| D Asisten lokal | Pengenal pola, konteks singkat, integrasi model lokal, validasi hasil | Gerbang kualitas dan kinerja model lulus pada perangkat utama |
| Rilis 1.0 | Tahap A sampai D dan regresi gabungan | Tidak ada klaim dukungan yang hanya berupa simulasi |

Urutan ini adalah keputusan pelaksanaan. Mengurangi salah satu format atau menunda AI lokal dari rilis 1.0 memerlukan keputusan lingkup yang dicatat, bukan penghilangan diam-diam.

Di luar rilis 1.0: website/iOS, akun, backend, sinkronisasi, API AI online, analytics, iklan, percakapan umum setara chatbot cloud, input suara, eksekusi pesan WhatsApp/email, integrasi Google Calendar langsung, dan tombol chat di atas aplikasi lain. Tidak perlu Supabase, Firebase, Cloudflare, atau Google Drive API.

# 4 Prinsip pengalaman pengguna

Agenda menjadi halaman awal, chat tersedia sebagai bantuan cepat. Satu tindakan utama per konteks. Judul kegiatan dan waktu harus lebih menonjol daripada dekorasi. Informasi belum lengkap ditanyakan, bukan ditebak. Status draf, tersimpan, terjadwal, terhambat, dan selesai harus dibedakan.

Perubahan jadwal dari chat ditampilkan sebagai pratinjau sebelum diterapkan. Formulir selalu tersedia ketika AI tidak tersedia. Chat tidak boleh mengatakan “sudah dijadwalkan” hanya karena model menghasilkan teks.

Tidak ada permintaan izin saat aplikasi baru dibuka tanpa konteks. Jelaskan manfaat izin sebelum mengarahkan ke izin sistem. Menolak izin tetap memungkinkan pencatatan dan melihat agenda.

# 5 Sistem desain UI v1.1

Acuan visual: mockup empat layar terakhir bertajuk “Pengingat Pribadi — Konsep UI v1.1”. Referensi pengguna mengarahkan gaya navigasi detached floating, kartu lembut, dan hierarki beranda yang tenang. Gambar inspirasi tidak disalin merek, konten langganan, atau fitur wellness-nya.

| Token | Ketentuan |
| --- | --- |
| Latar | Off-white #F8F6F2 |
| Permukaan | Putih #FFFFFF |
| Aksen utama | Ungu #6B4EFF |
| Aksen lembut | Lavender #EAE4FF |
| Kartu kegiatan berikutnya | Kuning hangat #FFD66B |
| Teks | Charcoal gelap; token final dipilih dengan pemeriksaan kontras |
| Bentuk | Radius kartu 20–24 dp, pill untuk filter/status |
| Spasi | Kelipatan 4/8 dp; padding layar sekitar 16–20 dp |
| Tipografi | Font sistem/Roboto; isi awal 14–16 sp, judul 22–28 sp |
| Ikon | Satu keluarga ikon outline; ikon aktif boleh filled |
| Sentuhan | Area interaktif minimum 48 × 48 dp |
| Efek | Bayangan ringan, transparansi terbatas; teks tidak bergantung pada blur |

Teks normal menargetkan kontras minimal 4,5:1. Dukung skala teks 200% tanpa kehilangan tindakan; gunakan scroll/reflow. Jangan mengunci ukuran layar berdasarkan gambar. Hormati safe area, keyboard, system bars, dan pengurangan animasi. Warna kategori disertai nama/ikon. Tema terang menjadi lingkup awal; tema gelap dapat ditunda.

# 6 Navigasi dan chat melayang

Navigasi utama berbentuk dock terpisah di bawah: Beranda, Agenda, Pengaturan. Tab aktif memakai pill lavender dan label. Dock hanya tampil pada halaman utama; disembunyikan pada chat penuh, form, detail, dan wizard impor. Tombol kembali mengikuti navigasi Android; jangan menghilangkan draf tanpa peringatan.

Tombol chat terpisah dari dock pada Beranda dan Agenda. Ketuk membuka Chat; tahan lalu geser memindahkan tombol. Setelah dilepas, tombol menempel ke tepi kiri/kanan dalam batas area aman. Simpan sisi dan posisi vertikal proporsional agar tetap valid setelah ukuran layar berubah. Sediakan reset posisi dan alternatif akses Asisten di Pengaturan untuk aksesibilitas.

Posisi awal kanan bawah di atas dock. Sediakan ruang konten bawah agar tombol tidak menutupi tindakan. Tampilkan petunjuk pindah hanya pada penggunaan pertama. Saat screen reader aktif, sediakan tindakan pindah kiri/kanan dan reset. Tidak meminta izin overlay sistem.

# 7 Spesifikasi layar

| ID | Layar | Isi dan tindakan |
| --- | --- | --- |
| UI-01 | Beranda | Sapaan, tanggal, strip minggu, kartu kegiatan berikutnya, ringkasan, agenda hari ini, + Pengingat, chat |
| UI-02 | Chat | Kembali, status Offline, pesan, draf tindakan, pilihan cepat, composer dan kirim, batal proses |
| UI-03 | Agenda | Kalender bulan, penanda kegiatan, tanggal terpilih, filter kategori, daftar, tombol Impor |
| UI-04 | Detail | Judul, waktu, tanggal/zona, kategori, ulangi, pengingat, catatan, status, selesai/tunda/ubah/hapus |
| UI-05 | Tambah dan edit | Judul, tanggal, jam/all-day, akhir opsional, kategori, catatan, ulangi, pengingat, Simpan |
| UI-06 | Pengaturan | Notifikasi dan status izin, privasi, model lokal, cadangan/pulihkan, reset chat, nama tampilan |
| UI-07 | Impor pilih | Jenis yang didukung, pemilih file, batas, histori kelompok impor |
| UI-08 | Impor periksa | Pilihan sheet/halaman/nama, pemetaan, pratinjau, error, duplikat, aturan shift, pengingat massal |
| UI-09 | Impor hasil | Ringkasan tersimpan/diabaikan/gagal, buka kelompok, batalkan impor |
| UI-10 | Kelompok impor | Nama/sumber, cakupan tanggal, jumlah, lihat kegiatan, pembaruan, pembatalan |
| UI-11 | Model lokal | Belum tersedia/memuat/siap/gagal, impor model, informasi lisensi, hapus/ganti |
| UI-12 | Kesiapan pengingat | Status notifikasi/alarm, penjelasan pembatasan dan tindakan perbaikan |

Beranda menampilkan maksimal tiga kegiatan terdekat sebelum “Lihat semua”. Ringkasan menghitung jumlah total hari terpilih dan jumlah selesai dari total tersebut. “Berikutnya” berarti occurrence aktif paling dekat setelah sekarang; overdue tampil di bagian Terlewat. Jika tidak ada, tampilkan pesan dan tombol tambah, bukan kartu contoh.

Setiap layar memiliki keadaan loading, kosong, data tersedia, dan gagal yang relevan. Berhasil disampaikan melalui snackbar/status yang bisa diakses. Penghapusan dan keluar dari draf kotor memerlukan konfirmasi. Simulasi tahap A diberi label “Data contoh”; hindari indikator izin/model palsu.

# 8 Model kegiatan dan aturan waktu

Bedakan kegiatan (event), kemunculan berulang (occurrence), dan pemicu notifikasi (trigger). Menutup notifikasi bukan menyelesaikan kegiatan. Lewat jam tidak otomatis berarti selesai.

Judul wajib setelah trim; kategori default Pribadi. Tanggal dan waktu wajib untuk pengingat berjam. Akhir opsional harus sesudah mulai, termasuk tanggal akhir esok untuk shift malam. Kegiatan seharian menyimpan tanggal kalender tanpa mengasumsikan tengah malam sebagai waktu notifikasi.

Simpan instant untuk pemicu, waktu lokal asal, dan ID zona IANA. Tampilkan tanggal penuh pada konfirmasi untuk istilah “besok/lusa”. Gunakan jam perangkat dan zona yang disampaikan secara eksplisit ke parser, bukan pengetahuan waktu model.

Jika pengguna mengganti zona, rilis awal mempertahankan jam lokal kegiatan dan menghitung ulang pemicu pada zona perangkat, dengan pemberitahuan perubahan. Impor ICS bertanda UTC/TZID mempertahankan instant/zona sumber. Form/detail menjelaskan perilakunya. DST atau waktu yang tidak valid harus dikonfirmasi, bukan dikoreksi diam-diam.

Jika jadwal sudah lewat saat dibuat, tawarkan ubah waktu atau simpan sebagai kegiatan terlewat tanpa alarm lampau. Tidak boleh otomatis mengubah jam 08.00 menjadi besok tanpa konfirmasi.

# 9 Pengulangan selesai dan tunda

Pengulangan manual awal: tidak berulang, harian, mingguan dengan pilihan hari, bulanan pada tanggal tertentu, tahunan; interval positif dan tanggal akhir opsional. Untuk tanggal 29/30/31 yang tidak ada pada bulan target, lewati bulan tersebut; jelaskan sebelum menyimpan. 29 Februari tahunan hanya muncul pada tahun kabisat.

Edit kegiatan berulang menawarkan “Kemunculan ini” dan “Seluruh rangkaian”. Edit seluruh rangkaian hanya mengubah kemunculan belum selesai; riwayat selesai dipertahankan. Hapus menawarkan cakupan yang sama.

Status occurrence: aktif, selesai, dibatalkan; keterlambatan dihitung dari waktu efektif. Tunda adalah perubahan waktu pengingat occurrence, bukan membuat rangkaian baru atau menggeser semua jadwal. Pilihan 10 menit, 30 menit, atau tanggal/jam tertentu. Tandai selesai membatalkan trigger occurrence terkait. Sediakan urungkan selesai.

Bentrokan ditentukan dari interval yang tumpang tindih; kegiatan tanpa akhir hanya dibandingkan sebagai waktu mulai bersamaan dan bukan dianggap berdurasi arbitrer. Tampilkan peringatan, tetapi izinkan menyimpan setelah ditinjau.

# 10 Penjadwalan dan notifikasi offline

Buat, edit, simpan, jadwalkan, terima, selesai, dan tunda harus bekerja dalam mode pesawat. Penjadwal memakai fasilitas Android; jangan menjalankan timer Dart atau model AI terus-menerus sebagai fondasi alarm.

Simpan seluruh jadwal di database. Jadwalkan jendela occurrence terdekat, isi ulang dan rekonsiliasi tanpa bergantung pada membuka layar chat. Gunakan identitas trigger stabil dan operasi idempoten. Jangan memasang semua alarm satu tahun secara membabi buta; horizon dan batas diputuskan setelah memeriksa API/plugin.

| Kondisi | Perilaku wajib |
| --- | --- |
| Aplikasi disapu dari recent | Pengingat yang sudah terdaftar tetap diuji |
| Reboot | Rekonstruksi jadwal sesudah boot sesuai batas platform; uji sebelum/sesudah unlock |
| Waktu atau zona berubah | Hitung ulang trigger relevan; cegah notifikasi ganda |
| Izin notifikasi ditolak | Data tetap tersimpan; tandai pengingat terhambat |
| Izin alarm presisi tidak tersedia | Jangan mengklaim presisi; jelaskan opsi/ketidakpresisian jika fallback diterapkan |
| HP mati saat jatuh tempo | Setelah pemulihan, tampilkan ringkasan yang terlewat; jangan membanjiri dengan seluruh alarm lama |
| Force stop dari pengaturan | Jelaskan perlunya membuka aplikasi kembali; jangan menjanjikan alarm tetap hidup |
| Update aplikasi | Pertahankan database dan rekonsiliasi trigger |

Pengingat default: saat kegiatan. Pengguna dapat memilih sebelum kegiatan. All-day tidak mengirim notifikasi kecuali pengguna memilih jam pengingat. Kanal suara/getar mengikuti pengaturan Android; tidak menjanjikan menembus Do Not Disturb.

Isi layar kunci disembunyikan secara default; tampilkan “Ada pengingat kegiatan”. Detail dibuka sesudah unlock. Aksi sensitif saat terkunci harus memerlukan unlock. Tunda tersedia hanya untuk occurrence yang sudah aktif, bukan draf atau kegiatan selesai. Kegiatan ulang yang terlewat tidak memicu ribuan notifikasi.

# 11 Asisten bahasa Indonesia offline

Lingkup asisten: membuat, mencari, menampilkan, mengubah, membatalkan, menyelesaikan, dan menunda kegiatan. Percakapan bebas dan jawaban pengetahuan umum bukan target rilis.

Alur: normalisasi pesan → pengenal perintah sederhana → model lokal jika diperlukan → keluaran terstruktur → validasi aplikasi → klarifikasi/pratinjau → konfirmasi → transaksi database → registrasi alarm → status faktual.

Keluaran terstruktur mencakup intent, candidate_event_ids, title, date/time expressions, repeat, category, missing_fields, dan clarification. Batasi intent pada daftar yang diizinkan. Tolak keluaran tidak valid; jangan mengeksekusi teks model sebagai SQL, kode, atau perintah sistem.

Tanggal relatif diproses secara deterministik sesudah interpretasi. “Jam 8” tanpa konteks pagi/malam memerlukan klarifikasi kecuali preferensi eksplisit tersedia. “Nanti sore”, “sebelum shift”, dan “habis kuliah” memerlukan waktu/acuan. “Ubah yang tadi” menggunakan referensi terakhir yang jelas; jika kandidat lebih dari satu, tampilkan pilihan.

Read-only seperti melihat agenda tidak perlu konfirmasi. Pembuatan, pengubahan, pembatalan, selesai, dan tunda melalui chat menampilkan kartu tindakan dahulu. Penghapusan rangkaian/kelompok menampilkan cakupan dan jumlah. Tombol langsung di UI dianggap tindakan eksplisit sesuai dialog yang ditentukan.

Riwayat percakapan lokal dapat dihapus tanpa menghapus agenda. Kirim ke model hanya konteks pendek dan kandidat relevan dari database, bukan seluruh riwayat setahun. Riwayat percakapan tidak boleh menjadi satu-satunya sumber data jadwal.

# 12 Model lokal dan gerbang kelayakan

Kandidat awal A26: Qwen3-0.6B terkuantisasi; pembanding Qwen3-1.7B. Kandidat S25 opsional: Qwen3-4B-Instruct-2507 4-bit. Mesin kandidat llama.cpp melalui penghubung native Flutter; LiteRT-LM adalah alternatif hanya jika format model dan integrasi terbukti kompatibel. Model final, kuantisasi, ukuran konteks, dan library penghubung tetap keputusan terbuka sampai benchmark.

Jangan memasang beberapa model sekaligus secara default. Distribusi awal melalui impor file lokal terverifikasi atau bundling yang layak. Penggunaan inti tidak boleh memerlukan unduhan tersembunyi. Tampilkan nama/model revision, ukuran, checksum, lisensi dan status kesiapan. Tolak file tidak kompatibel; pertahankan model sebelumnya ketika pemasangan baru gagal. Lisensi model dan runtime disertakan pada distribusi.

Jalankan inferensi di luar thread UI. Sediakan pembatalan dan timeout. Model dimuat saat diperlukan dan dapat dilepas saat tekanan memori; alarm tetap independen. Mulai benchmark CPU, optimasi GPU/NPU hanya berdasarkan dukungan aktual, bukan nama flagship.

Gerbang awal yang diusulkan: 100 perintah Indonesia berlabel beserta variasi informal, konteks lanjutan, dan ambigu; minimal 90% rencana tindakan benar pada kasus lengkap; seluruh kasus kurang informasi kritis menolak menebak; tidak ada perubahan database langsung oleh model. Ukur respons dingin/hangat, p50/p95, peak memory, crash, dan suhu setelah 20 permintaan.

Target pengalaman awal: respons hangat sederhana p95 ≤ 5 detik; hentikan dan tawarkan form pada timeout 20 detik. Jika gagal, kecilkan model/konteks atau lanjut parser/form; catat kegagalan gerbang dan jangan mengklaim dukungan AI penuh.

# 13 Impor multiformat

| Format rilis | Jalur baca | Perilaku khusus |
| --- | --- | --- |
| XLSX | Parser tabel lokal | Pilih sheet, header, rentang, baris nama atau kolom tanggal |
| CSV | Parser lokal | Tinjau delimiter, encoding, format tanggal |
| ICS | Parser kalender | UID, DTSTART/DTEND, TZID, RRULE, pengecualian dan pembatalan harus diperiksa |
| PDF teks | Ekstraksi teks lokal | Pilih halaman; susunan tabel mungkin memerlukan pemetaan manual |
| PDF scan | Render halaman dan OCR lokal | Tampilkan sumber berdampingan dengan hasil koreksi |
| JPG/JPEG/PNG | OCR lokal | Koreksi rotasi/crop, pratinjau, hasil bukan jadwal final |

XLS lama, XLSM, HEIC, dokumen terenkripsi/password, formula/makro yang harus dieksekusi dan URL kalender langsung tidak termasuk dukungan awal. Tawarkan konversi/ekspor ke format yang didukung. Jangan menjalankan makro, formula eksternal, atau instruksi dalam file.

Batas awal yang diusulkan: 20 MB per file, 50 halaman PDF per sesi, 2.000 kandidat kegiatan per sesi. Pemrosesan bertahap dengan progres/batal dan pemilihan subset; penyesuaian batas harus berdasarkan uji A26.

Langkah wajib: pilih file → cek format/batas → pilih bagian/nama → petakan tanggal/judul/jam → aturan shift → pratinjau → perbaiki data → pilih duplikat/pengingat → konfirmasi → commit atomik kelompok → ringkasan. Membatalkan sebelum commit tidak membuat kegiatan.

Roster mendatar didukung melalui pemetaan: tanggal dapat berada di header kolom, pengguna pada satu baris. Jangan membatasi hanya tabel satu kegiatan per baris. Jika banyak nama, wajib memilih nama target. Jangan mengimpor nama orang lain secara otomatis.

Kode S/M/OS/OFF/Cuti dipetakan pengguna ke arti dan jam; tidak menganggap jam shift atau pola roster tertentu. Shift malam memiliki tanggal akhir esok. Off/cuti dapat menjadi kegiatan seharian tanpa pengingat. Simpan preset pemetaan yang dapat diedit.

Tanggal tanpa tahun dan 01/02 yang ambigu wajib diputuskan sebelum commit. OCR tidak menjamin struktur tabel benar; setiap baris ambigu diberi alasan dan wajib diperbaiki atau dikecualikan. File tidak andal memiliki jalur manual; tidak ada janji “semua foto otomatis sempurna”.

ICS dengan pola yang belum didukung editor harus ditandai; boleh diekspansi ke occurrence dalam rentang satu tahun yang dipilih, dengan keterangan bahwa hasil menjadi jadwal tetap. Jangan membuang EXDATE/RECURRENCE-ID secara diam-diam. Bila tidak dapat diproses aman, blok baris/rangkaian terkait.

# 14 Duplikat pembaruan dan pembatalan impor

Simpan batch_id, hash file, lokasi sumber (sheet/baris/halaman), original record key dan jejak koreksi. Identitas ICS mengutamakan UID dan recurrence identifier. Untuk tabel, bandingkan sumber, judul yang dinormalisasi, waktu/zona, dan pemetaan nama; persamaan judul saja tidak cukup.

Impor file identik harus menawarkan abaikan atau periksa, bukan membuat duplikat diam-diam. Tampilkan jumlah baru, mungkin duplikat, berubah, dan bermasalah. Duplikat samar tidak otomatis digabung.

Pembaruan kelompok menampilkan diff lama/baru. Edit manual pengguna tidak ditimpa tanpa pilihan. Pengguna memilih tambah saja atau ganti item belum selesai yang terkait. Riwayat selesai dipertahankan.

Pembatalan kelompok menampilkan cakupan dan konfirmasi; batalkan/hapus item aktif milik kelompok dan trigger terkait, pertahankan audit/riwayat selesai. Pengingat pribadi di luar batch tidak berubah. Jika item impor sudah diedit, tunjukkan dan izinkan mempertahankannya dengan melepas hubungan batch.

# 15 Penyimpanan lokal dan arsitektur

Flutter/Dart untuk UI dan logika aplikasi. SQLite menjadi sumber utama. Pilihan package database, state management, routing, alarm, file parser, dan OCR diputuskan setelah verifikasi kompatibilitas/lisensi. Hindari menambah backend untuk kebutuhan lokal.

Pisahkan presentation, application/domain, dan data/platform melalui interface. Modul: agenda, reminder scheduler, chat/interpreter, import, local model, settings, backup. Semua tindakan menggunakan layanan domain yang sama, baik dari UI maupun chat. Tahap A menggunakan repository data contoh yang dapat diganti, bukan logika palsu di setiap widget.

| Entitas | Data utama |
| --- | --- |
| Event | ID, judul, kategori, catatan, waktu/zona, all-day, recurrence, revision |
| Occurrence | ID stabil, event ID, original start, waktu efektif, status, completed_at, pengecualian |
| Trigger | ID, occurrence ID, fire_at, scheduler ID, status, revision |
| ImportBatch | Nama, hash/sumber, preset, cakupan, ringkasan, status |
| ImportRecord | Source key/lokasi, normalized fields, error/koreksi, event ID |
| ChatMessage | ID, role, teks, waktu, referensi action draft |
| ActionDraft | Intent/payload tervalidasi, status, target revision, expiry |
| Settings | Nama, privasi, zona, posisi chat, preferensi |
| ModelInstallation | Identitas, format, checksum, path internal, lisensi, status |

Gunakan transaksi untuk perubahan data dan rencana trigger, lalu worker rekonsiliasi yang dapat mengulang aman karena operasi OS dan database tidak atomik bersama. Cegah double tap, action draft kedaluwarsa, dan perubahan pada event revision lama. Migrasi database harus diuji tanpa kehilangan data.

# 16 Privasi cadangan dan kegagalan

Tidak ada login, API AI, analytics, telemetry isi, atau sinkronisasi. File sumber dan percakapan diproses lokal. Log pengembangan tidak memuat isi kegiatan/file; nonaktifkan log sensitif pada rilis. Bersihkan file temporer OCR setelah selesai/batal.

Cadangan manual berupa paket versioned yang memuat database/logika data dan pengaturan; model besar dan file sumber dikecualikan secara default. Sediakan enkripsi cadangan dengan kata sandi; format dan library dipilih sebelum tahap B selesai. Jelaskan bahwa lupa kata sandi berarti tidak bisa memulihkan.

Pemulihan memeriksa versi/checksum sebelum mengganti data; mode awal “ganti seluruh data” dengan konfirmasi dan cadangan pra-pemulihan, bukan merge otomatis. Rekonsiliasi alarm setelah restore. Cadangan berisi waktu asli dan zona. Aplikasi menawarkan ekspor melalui pemilih file Android; tidak ada unggah cloud otomatis.

Nonaktifkan backup cloud otomatis sistem pada rilis offline dan periksa konfigurasi transfer perangkat agar janji data lokal tidak bertentangan dengan perilaku platform. Akses file memakai system picker, tanpa izin seluruh penyimpanan bila tidak diperlukan. Saat penyimpanan penuh, transaksi gagal aman dan UI tidak menyatakan tersimpan.

# 17 Kriteria penerimaan

| ID | Skenario | Lulus jika |
| --- | --- | --- |
| AC-01 | Prototipe UI | Semua layar/navigasi dapat digunakan dengan data contoh dan label simulasi |
| AC-02 | Chat melayang | Dapat dipindah/reset, posisi aman dan persisten, ada akses alternatif |
| AC-03 | Mode pesawat | Buat/edit/terima/selesai/tunda berjalan; tidak meminta login/koneksi |
| AC-04 | Validasi waktu | Ambigu meminta klarifikasi; lampau tidak otomatis berubah menjadi besok |
| AC-05 | Draf chat | Tidak ada data/trigger baru sebelum konfirmasi; status faktual setelah commit |
| AC-06 | Selesai/tunda | Tidak memicu alarm lama/ganda; rangkaian lain tidak ikut bergeser |
| AC-07 | Reboot/clock | Jadwal dipulihkan/ditinjau ulang sesuai batas platform; missed diringkas |
| AC-08 | Izin ditolak | Agenda tetap bisa dikelola dan status terhambat terlihat |
| AC-09 | Privasi | Layar kunci tidak menampilkan isi; model dan OCR tidak mengirim data |
| AC-10 | Impor | Setiap format rilis diuji dengan hasil benar atau error/klarifikasi aman |
| AC-11 | Roster | Memilih satu nama, shift lintas tengah malam, off/cuti, tanggal header |
| AC-12 | Duplikat | Impor identik tidak menggandakan otomatis; update menampilkan diff |
| AC-13 | Rollback | Batal pra-commit nol kegiatan; pembatalan batch tidak merusak item pribadi |
| AC-14 | AI gagal | UI tidak membeku; timeout/form tersedia; jadwal existing tetap berfungsi |
| AC-15 | Cadangan | Restore mengembalikan data dan alarm; korup/password salah gagal aman |
| AC-16 | Aksesibilitas | Skala teks 200%, TalkBack, area sentuh, keyboard tidak menutup tindakan |
| AC-17 | Beban tahunan | 2.000 kandidat/366 hari diproses dengan progres/batal tanpa kehilangan data |
| AC-18 | Upgrade | Migrasi mempertahankan kegiatan, riwayat, draft dan identitas trigger |

Unit test difokuskan pada parser waktu/ulang/shift, deduplikasi, validator intent, dan aturan domain. Integration test mencakup transaksi, migrasi, rollback, model bridge dan backup. Pengujian notifikasi, Doze, reboot, layar terkunci, izin ditolak/dicabut, recent swipe dan force stop dilakukan pada perangkat nyata; simulator saja tidak cukup.

Catat selisih jadwal dan penerimaan aktual, kondisi izin, mode daya dan versi sistem. Target awal alarm presisi ±60 detik pada kondisi uji yang memenuhi izin ditetapkan sebagai sasaran verifikasi, bukan garansi semua kondisi.

# 18 Instruksi pelaksanaan Claude Code

Mulai hanya tahap A. Baca PRD dan gambar UI v1.1, periksa repository dan instruksi proyek yang ada sebelum mengubah file. Bila repository belum tersedia, jelaskan struktur proyek yang akan dibuat; jangan mengarang akses GitHub/perangkat. Gunakan Flutter dan tema berbasis token. Pertahankan pemisahan data contoh dari domain.

Tahap A wajib menghasilkan: proyek Flutter yang bisa dijalankan, seluruh layar pada daftar UI, navigasi, komponen reusable, interaksi chat melayang, keadaan UI, README perintah build/run, dan daftar simulasi/belum terintegrasi. Gunakan teks Indonesia yang konsisten. Jangan memasukkan backend, akun, API AI, atau model besar pada tahap UI.

Verifikasi dengan formatter, analyzer, widget test bernilai untuk navigasi/drag/draft, dan pemeriksaan visual pada ukuran A26. Jangan mengklaim telah diuji di HP jika hanya emulator. Screenshot harus membedakan contoh data dari hasil fungsi nyata.

Setiap tahap menyerahkan daftar perubahan, cara mencoba, pemeriksaan yang benar-benar dilakukan, keterbatasan, dan kriteria yang belum lulus. Lanjut tahap berikutnya mengikuti keputusan pengguna; permintaan pembuatan PRD ini sendiri tidak memerintahkan menulis kode atau membuat APK.

# 19 Keputusan terbuka dan risiko

| Keputusan | Penyelesaian |
| --- | --- |
| Versi Android/One UI aktual | Catat dari A26 sebelum menetapkan SDK dan tes alarm |
| Package Flutter/native | Verifikasi pemeliharaan, lisensi, format dan kompatibilitas; pin versi |
| Model dan kuantisasi | Benchmark A26; S25 hanya tambahan |
| Distribusi model | Pilih bundling atau impor lokal dengan checksum dan lisensi |
| Batas/horizon alarm | Uji API, plugin, daya dan reboot sebelum final implementasi |
| Parser XLSX/PDF/OCR | Uji sampel nyata roster dan jadwal kuliah pengguna |
| Batas file dan kinerja | Validasi target awal pada A26 lalu dokumentasikan perubahan |
| Penamaan aplikasi dan ikon | “Pengingat Pribadi” adalah nama kerja; tidak menghalangi prototipe |
| Format enkripsi cadangan | Tetapkan sebelum fitur cadangan rilis |

Risiko utama: bahasa informal disalahartikan, struktur OCR salah, notifikasi dibatasi OS, model lambat/panas, serta format impor terlalu beragam. Mitigasi wajib adalah klarifikasi, preview/koreksi, status kesiapan notifikasi, benchmark, dan kegagalan aman. Tidak ada risiko yang diselesaikan hanya dengan menampilkan pesan sukses.

# 20 Referensi teknis dan aturan acuan

Referensi berikut adalah titik pemeriksaan implementasi, bukan benchmark perangkat: [Flutter platform channels](https://docs.flutter.dev/platform-integration/platform-channels), [Android offline first](https://developer.android.com/topic/architecture/data-layer/offline-first), [Android alarm scheduling](https://developer.android.com/develop/background-work/services/alarms/schedule), [ML Kit text recognition](https://developers.google.com/ml-kit/vision/text-recognition/v2/android), [llama.cpp Android](https://github.com/ggml-org/llama.cpp/blob/master/docs/android.md), [Qwen3 0.6B](https://huggingface.co/Qwen/Qwen3-0.6B), [Qwen3 1.7B](https://huggingface.co/Qwen/Qwen3-1.7B), [Qwen3 4B Instruct 2507](https://huggingface.co/Qwen/Qwen3-4B-Instruct-2507).

Urutan acuan: keputusan eksplisit terbaru pengguna → PRD → spesifikasi perilaku/komponen → mockup visual → data contoh. Jika gambar berbeda dengan aturan tertulis, perilaku mengikuti PRD. Revisi kebutuhan harus dicatat dengan versi dan dampaknya. Status “final” menetapkan baseline produk; keputusan teknis yang ditandai terbuka tetap memerlukan bukti sebelum dipilih.

# 21 Alat desain dan pemeriksaan UI untuk Claude Code

Tambahan 27 November 2026: gunakan Figma sebagai jalur desain editable bila koneksi dan file tersedia. Kebutuhan ini tidak berarti plugin telah dipasang atau desain native Figma telah dibuat. Gambar UI v1.1 saat ini adalah referensi raster, bukan file Figma berlapis.

| Alat atau kemampuan | Peran | Ketentuan |
| --- | --- | --- |
| Figma Design dan Figma MCP resmi untuk Claude Code | Membaca konteks frame, komponen, variables dan layout; mendukung handoff desain | Direkomendasikan bila ada file/frame yang bisa diakses; gunakan plugin resmi yang kompatibel dengan Claude Code |
| Flutter Material 3 | Fondasi widget dan perilaku Android | Terapkan token UI v1.1; tidak mengganti desain menjadi tampilan bawaan tanpa penyesuaian |
| Flutter Inspector dan DevTools | Memeriksa layout, overflow, rebuild dan performa | Digunakan selama implementasi |
| Widget test dan golden test terpilih | Memeriksa navigasi, drag chat, keadaan layar dan regresi visual | Snapshot harus menggunakan ukuran, font dan data contoh stabil |
| Pemeriksaan perangkat Android dan aksesibilitas | Memeriksa sentuhan, TalkBack, keyboard, skala teks dan safe area | Hasil perangkat nyata dilaporkan terpisah dari emulator |

Figma MCP memberi konteks desain kepada agen; bukan jaminan konversi desain menjadi aplikasi selesai. Hubungkan secara terpisah pada lingkungan Claude Code. Plugin Figma di percakapan ChatGPT tidak otomatis memasang MCP pada Claude Code. Pastikan akses/tier akun dan kemampuan tool yang tersedia sebelum menjanjikan baca atau tulis desain.

Urutan kerja tahap A: tetapkan tokens → susun komponen reusable dan varian → susun 12 layar beserta state → tautkan frame/node yang relevan ke Claude Code → implementasikan widget Flutter → bandingkan screenshot → perbaiki perbedaan layout dan aksesibilitas. Susunan Figma yang disarankan: Foundations, Components, Screens, Flows. Gunakan Auto Layout, constraints, text styles, color variables dan komponen dengan state default/pressed/disabled/loading/error.

Komponen minimal: floating dock, draggable chat button, weekly date strip, next-event card, agenda row, category/status chip, chat bubble, action draft, composer, form field, dialog konfirmasi dan import stepper. Definisikan ukuran, padding, radius, typographic hierarchy dan perilaku responsive; jangan hanya menaruh gambar sebagai satu layer lalu menyebutnya desain editable.

Jika Figma belum tersambung atau belum ada file, tahap UI tetap bisa dikerjakan dari PRD dan mockup menggunakan token Flutter. Catat bahwa presisi desain dibatasi referensi gambar. Jangan mengarang node ID atau mengklaim screenshot adalah file desain native. Uji visual tetap wajib.

Tidak wajib menambahkan skill web seperti React/Tailwind untuk proyek Flutter. Jika memakai skill tambahan untuk mobile UI, periksa dukungan Flutter/Dart, sumber, lisensi dan instruksinya sebelum memasang; nama skill tidak boleh dianggap bukti kemampuan.

Aplikasi Android hasil akhir tetap offline. Koneksi Figma dan unduhan alat saat pengembangan tidak menjadi dependency runtime aplikasi.

Referensi: [Figma MCP untuk Claude Code](https://help.figma.com/hc/en-us/articles/39888612464151-Claude-Code-and-Figma-Set-up-the-MCP-server), [Figma MCP versus agen](https://developers.figma.com/docs/figma-mcp-server/mcp-vs-agent/), [Figma remote MCP](https://developers.figma.com/docs/figma-mcp-server/remote-server-installation/).

