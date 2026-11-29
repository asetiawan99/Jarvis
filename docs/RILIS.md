# Rilis RITME — APK bertanda tangan, verifikasi developer, regulasi

Distribusi: **sideload** (APK dipasang langsung, bukan Google Play), nama paket **`com.antech.ritme`**, didaftarkan di **Android Developer Console** (keputusan pengguna 29 Nov 2026).

Login, pengisian formulir, pembuatan kunci, dan kata sandi dikerjakan **pemilik produk sendiri**. Claude menyiapkan konfigurasi, perintah, dan memeriksa hasil build. Dokumen ini daftar persiapan, **bukan nasihat hukum**.

## 1. Membuat kunci rilis (sekali, oleh pemilik produk)

Kunci rilis = identitas aplikasi. **Bila hilang, pembaruan RITME tidak bisa dipasang di atas versi lama dan nama paket tidak bisa didaftarkan ulang dengan kunci lain.** Simpan dua salinan di tempat aman (mis. flashdisk terenkripsi + pengelola kata sandi). Jangan disimpan di folder proyek, jangan di-commit, jangan dikirim lewat chat.

**Status (29 Nov 2026): kunci sudah dibuat** di `E:\Project\Keystore\ritme-release.jks` (alias `ritme`, RSA 4096, PKCS12). Folder itu di luar repo. Langkah di bawah hanya untuk catatan atau bila kunci harus dibuat di laptop baru. **Jangan membuat kunci baru untuk RITME**: pembaruan harus selalu memakai kunci yang sama.

### 1a. Buat kunci (PowerShell, JDK dari Android Studio)

Folder tujuan harus sudah ada; bila belum, `keytool` gagal dengan `FileNotFoundException` setelah semua pertanyaan dijawab.

```powershell
New-Item -ItemType Directory -Force E:\Project\Keystore
```

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore E:\Project\Keystore\ritme-release.jks -alias ritme -keyalg RSA -keysize 4096 -validity 10000
```

`keytool` menanyakan kata sandi dan identitas (nama, organisasi, kota, provinsi, kode negara `ID`, lalu `yes`). **Ketik sendiri**; jangan dibagikan ke siapa pun termasuk Claude. Format bawaan JDK modern adalah PKCS12: kata sandi kunci sama dengan kata sandi keystore, jadi cukup satu kata sandi.

### 1b. Buat `android/key.properties` (PowerShell + Notepad)

Salin file contoh lewat perintah (bukan "File baru" di Notepad, yang bisa tersimpan sebagai `key.properties.txt`):

```powershell
Copy-Item android\key.properties.example android\key.properties
```

```powershell
notepad android\key.properties
```

Isi lalu simpan (Ctrl+S):

```
storeFile=E:/Project/Keystore/ritme-release.jks
storePassword=kata-sandi-anda
keyAlias=ritme
keyPassword=kata-sandi-anda
```

Aturan: garis miring `/` pada path; tanpa tanda kutip; tanpa spasi di sekitar `=`; `storePassword` dan `keyPassword` sama; karakter `\` di kata sandi ditulis `\\`. File ini diabaikan git (`android/.gitignore`).

Cek kata sandi cocok dengan kunci (diminta kata sandi, hasilnya `PrivateKeyEntry` dan sidik jari):

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -keystore E:\Project\Keystore\ritme-release.jks -alias ritme
```

## 2. Build APK rilis

Galaxy A26 memakai prosesor arm64, jadi cukup satu APK arm64:

```powershell
flutter build apk --release --target-platform android-arm64
```

Hasil: `build\app\outputs\flutter-apk\app-release.apk`. Tanpa `key.properties`, build rilis **sengaja gagal** dengan pesan, agar tidak ada APK rilis bertanda tangan debug.

Periksa tanda tangan dan catat sidik jari SHA-256 (dipakai untuk pendaftaran). `apksigner` butuh Java; bila muncul "JAVA_HOME is not set", jalankan baris pertama dulu di jendela yang sama:

```powershell
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
```

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.0.0\apksigner.bat" verify --verbose --print-certs build\app\outputs\flutter-apk\app-release.apk
```

Sidik jari juga bisa dibaca dari kunci:

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore E:\Project\Keystore\ritme-release.jks -alias ritme
```

Hasil build rilis pertama (29 Nov 2026, versi 0.5.0+5, 76,7 MB): tanda tangan valid (skema v2), sertifikat `CN=Andi Setiawan, O=ANtech, L=Balangan, ST=Kalimantan Selatan, C=ID`, RSA 4096.

**SHA-256 sertifikat rilis RITME:**

```
FF:1E:BF:BD:86:27:B1:D7:34:7F:A1:57:20:BD:A6:92:4E:99:67:69:CE:F8:C8:DD:58:14:18:B8:C2:23:8B:CC
```

Setiap build rilis berikutnya harus menunjukkan sidik jari yang sama.

## 3. Verifikasi developer Android dan pendaftaran nama paket

Menurut panduan pihak ketiga, verifikasi developer Android berlaku di Indonesia sejak 30 September 2026. Aplikasi sideload yang belum terdaftar dapat diblokir di HP Android bersertifikat. **Cek tanggal dan langkah di halaman resmi Google sebelum mendaftar**, karena detailnya berubah-ubah.

Langkah (dikerjakan pemilik produk di browser, setelah login sendiri):

1. Buat akun **Android Developer Console** (khusus distribusi di luar Google Play) dan selesaikan **verifikasi identitas** (data pribadi/usaha dan dokumen resmi).
2. **Daftarkan nama paket** `com.antech.ritme` dengan **sidik jari SHA-256 sertifikat kunci rilis** dari langkah 2 (atau sertifikat publik `.pem`, sesuai yang diminta console).
3. Bila console meminta bukti kepemilikan kunci, ikuti instruksinya. Claude bisa membantu membangun APK bukti dengan kunci yang sama.
4. Setelah terdaftar, pasang `app-release.apk` di Galaxy A26.

**Status (29 Nov 2026):** `com.antech.ritme` sudah diajukan dengan nama sapaan "RITME" dan sidik jari di atas. Status di console: **Sedang ditinjau**. Belum ada permintaan APK bukti kepemilikan.

Catatan: ID lama `com.antech.jarvis` (build uji) adalah aplikasi berbeda. Data uji di HP tidak ikut pindah; hapus aplikasi lama setelah RITME terpasang.

## 4. Regulasi dan kepatuhan (persiapan)

| Hal | Status di aplikasi | Yang perlu dilakukan pemilik produk |
|---|---|---|
| **UU PDP No. 27/2022** | Data agenda, chat, impor diproses dan disimpan hanya di HP; tanpa akun, server, analytics. Cadangan terenkripsi atas tindakan pengguna. | Kebijakan privasi: `docs/KEBIJAKAN_PRIVASI.md` (disertakan juga di aplikasi: Pengaturan → Kebijakan privasi; lisensi di Pengaturan → Lisensi pihak ketiga). Tinjau isinya, isi tanggal berlaku dan kontak. |
| **Izin Android** | Notifikasi, alarm presisi (diaktifkan pengguna), boot, pengecualian baterai, internet (hanya unduh model). Tanpa kamera, lokasi, kontak, penyimpanan. | — |
| **Lisensi pihak ketiga** | Daftar lisensi paket (otomatis), plus Tesseract tessdata (Apache-2.0), model Qwen3 (Apache-2.0), llama.cpp/llamadart (MIT) di layar Lisensi. | — |
| **PSE lingkup privat (Komdigi)** | Aplikasi tidak memiliki server dan tidak mengumpulkan data pengguna. | Kewajiban pendaftaran PSE bergantung pada penyelenggaraan sistem elektronik untuk publik. Bila RITME akan dibagikan ke publik/organisasi, **konsultasikan** apakah perlu didaftarkan di OSS/PSE Komdigi. |
| **Merek "RITME Permata Hati"** | Logo dan nama dari pemilik produk. | Pastikan hak pakai nama/logo (opsional: cek PDKI). |

## 5. Ceklis sebelum membagikan APK

- [x] `flutter build apk --release --target-platform android-arm64` sukses dengan kunci rilis (29 Nov 2026)
- [x] `apksigner verify` menunjukkan sertifikat rilis (bukan "Android Debug")
- [ ] Nama paket terdaftar di Android Developer Console dengan SHA-256 yang sama (diajukan, sedang ditinjau)
- [ ] Ceklis uji A26 (C-1, C-2, D) lulus
- [ ] Salinan kunci rilis tersimpan di dua tempat (dikonfirmasi pemilik produk)
- [ ] Kontak dan tanggal berlaku di `docs/KEBIJAKAN_PRIVASI.md` dan `assets/legal/kebijakan_privasi.md` diisi
