# Rilis RITME — APK bertanda tangan, verifikasi developer, regulasi

Distribusi: **sideload** (APK dipasang langsung, bukan Google Play), nama paket **`com.antech.ritme`**, didaftarkan di **Android Developer Console** (keputusan pengguna 29 Nov 2026).

Login, pengisian formulir, pembuatan kunci, dan kata sandi dikerjakan **pemilik produk sendiri**. Claude menyiapkan konfigurasi, perintah, dan memeriksa hasil build. Dokumen ini daftar persiapan, **bukan nasihat hukum**.

## 1. Membuat kunci rilis (sekali, oleh pemilik produk)

Kunci rilis = identitas aplikasi. **Bila hilang, pembaruan RITME tidak bisa dipasang di atas versi lama dan nama paket tidak bisa didaftarkan ulang dengan kunci lain.** Simpan dua salinan di tempat aman (mis. flashdisk terenkripsi + pengelola kata sandi). Jangan disimpan di folder proyek, jangan di-commit, jangan dikirim lewat chat.

Di PowerShell (JDK dari Android Studio), buat folder di luar proyek lalu jalankan:

```powershell
New-Item -ItemType Directory -Force C:\Users\USER\kunci-rilis
```

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore C:\Users\USER\kunci-rilis\ritme-release.jks -alias ritme -keyalg RSA -keysize 4096 -validity 10000 -storetype JKS
```

`keytool` akan menanyakan kata sandi dan identitas (nama, organisasi "Permata Hati", kota, kode negara `ID`). **Ketik sendiri**; jangan dibagikan ke siapa pun termasuk Claude.

Lalu salin `android/key.properties.example` menjadi `android/key.properties` dan isi path serta kata sandi. File ini sudah diabaikan git (`android/.gitignore`).

## 2. Build APK rilis

Galaxy A26 memakai prosesor arm64, jadi cukup satu APK arm64:

```powershell
flutter build apk --release --target-platform android-arm64
```

Hasil: `build\app\outputs\flutter-apk\app-release.apk`. Tanpa `key.properties`, build rilis **sengaja gagal** dengan pesan, agar tidak ada APK rilis bertanda tangan debug.

Periksa tanda tangan dan catat sidik jari SHA-256 (dipakai untuk pendaftaran):

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.0.0\apksigner.bat" verify --print-certs build\app\outputs\flutter-apk\app-release.apk
```

Sidik jari juga bisa dibaca dari kunci:

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore C:\Users\USER\kunci-rilis\ritme-release.jks -alias ritme
```

## 3. Verifikasi developer Android dan pendaftaran nama paket

Menurut panduan pihak ketiga, verifikasi developer Android berlaku di Indonesia sejak 30 September 2026. Aplikasi sideload yang belum terdaftar dapat diblokir di HP Android bersertifikat. **Cek tanggal dan langkah di halaman resmi Google sebelum mendaftar**, karena detailnya berubah-ubah.

Langkah (dikerjakan pemilik produk di browser, setelah login sendiri):

1. Buat akun **Android Developer Console** (khusus distribusi di luar Google Play) dan selesaikan **verifikasi identitas** (data pribadi/usaha dan dokumen resmi).
2. **Daftarkan nama paket** `com.antech.ritme` dengan **sidik jari SHA-256 sertifikat kunci rilis** dari langkah 2 (atau sertifikat publik `.pem`, sesuai yang diminta console).
3. Bila console meminta bukti kepemilikan kunci, ikuti instruksinya. Claude bisa membantu membangun APK bukti dengan kunci yang sama.
4. Setelah terdaftar, pasang `app-release.apk` di Galaxy A26.

Catatan: ID lama `com.antech.jarvis` (build uji) adalah aplikasi berbeda. Data uji di HP tidak ikut pindah; hapus aplikasi lama setelah RITME terpasang.

## 4. Regulasi dan kepatuhan (persiapan)

| Hal | Status di aplikasi | Yang perlu dilakukan pemilik produk |
|---|---|---|
| **UU PDP No. 27/2022** | Data agenda, chat, impor diproses dan disimpan hanya di HP; tanpa akun, server, analytics. Cadangan terenkripsi atas tindakan pengguna. | Kebijakan privasi: `docs/KEBIJAKAN_PRIVASI.md` (disertakan juga di aplikasi: Pengaturan → Privasi & lisensi). Tinjau isinya, cantumkan kontak. |
| **Izin Android** | Notifikasi, alarm presisi (diaktifkan pengguna), boot, pengecualian baterai, internet (hanya unduh model). Tanpa kamera, lokasi, kontak, penyimpanan. | — |
| **Lisensi pihak ketiga** | Daftar lisensi paket (otomatis), plus Tesseract tessdata (Apache-2.0), model Qwen3 (Apache-2.0), llama.cpp/llamadart (MIT) di layar Lisensi. | — |
| **PSE lingkup privat (Komdigi)** | Aplikasi tidak memiliki server dan tidak mengumpulkan data pengguna. | Kewajiban pendaftaran PSE bergantung pada penyelenggaraan sistem elektronik untuk publik. Bila RITME akan dibagikan ke publik/organisasi, **konsultasikan** apakah perlu didaftarkan di OSS/PSE Komdigi. |
| **Merek "RITME Permata Hati"** | Logo dan nama dari pemilik produk. | Pastikan hak pakai nama/logo (opsional: cek PDKI). |

## 5. Ceklis sebelum membagikan APK

- [ ] `flutter build apk --release --target-platform android-arm64` sukses dengan kunci rilis
- [ ] `apksigner verify` menunjukkan sertifikat rilis (bukan "Android Debug")
- [ ] Nama paket terdaftar di Android Developer Console dengan SHA-256 yang sama
- [ ] Ceklis uji A26 (C-1, C-2, D) lulus
- [ ] Salinan kunci rilis tersimpan di dua tempat
