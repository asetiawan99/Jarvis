# Aset Android RITME Permata Hati

Simbol Poros digambar kembali sebagai cincin terbuka dan jarum jam dari
referensi logo. Paletnya hijau tua (#144B45) dan ivory (#F6F5F0).

Paket ini merupakan alternatif untuk paket Prisma. Gunakan satu versi aset
dalam proyek. Jika sebelumnya memakai Prisma, perbarui juga referensi
windowSplashScreenBackground ke @color/ritme_poros_ivory.

## Ikon aplikasi dan notifikasi

Gabungkan **isi** folder res/ dengan app/src/main/res/ pada modul aplikasi.
Di AndroidManifest.xml, atur atribut berikut pada elemen application:

    android:icon="@mipmap/ic_ritme_launcher"
    android:roundIcon="@mipmap/ic_ritme_launcher"

Tersedia ikon adaptif (API 26+), lapisan ikon bertema (API 33+), dan PNG
dalam berbagai kepadatan untuk versi Android yang lebih lama. Pada builder
notifikasi pengingat yang sudah ada, tambahkan:

    .setSmallIcon(R.drawable.ic_ritme_notification)

Ini ikon kecil untuk status bar. Android dapat mewarnainya mengikuti sistem.
ritme_notification_96.png disertakan sebagai aset PNG terpisah.

## Layar pembuka

Gunakan Jetpack SplashScreen pada activity yang menangani MAIN / LAUNCHER.
Simbol Poros tampil di tengah. Android 12 ke atas juga dapat menampilkan
nama merek di bagian bawah sesuai posisi yang ditentukan sistem. Di bawah
RITME tertulis “Reminder Tanggal dan Manajemen Event”, diikuti “Permata Hati”.

1. Pastikan compileSdk minimal 33 untuk set resource ini. Gunakan versi
   androidx.core:core-splashscreen yang cocok dengan proyek. Contoh untuk
   blok dependencies pada Gradle Kotlin DSL:

       implementation("androidx.core:core-splashscreen:1.2.0")

2. Tambahkan style berikut di dalam resources pada file tema. Ganti
   @style/Theme.Ritme dengan nama tema utama yang sudah dipakai proyek.
   Jika proyek sudah punya tema splash, sesuaikan tema yang sudah ada.

       <style name="Theme.Ritme.Starting" parent="Theme.SplashScreen">
           <item name="windowSplashScreenBackground">@color/ritme_poros_ivory</item>
           <item name="windowSplashScreenAnimatedIcon">@drawable/ic_ritme_splash</item>
           <item name="android:windowSplashScreenBrandingImage">@drawable/ritme_splash_branding</item>
           <item name="postSplashScreenTheme">@style/Theme.Ritme</item>
       </style>

3. Atur android:theme="@style/Theme.Ritme.Starting" pada activity launcher.
4. Tambahkan import berikut pada activity launcher:

       import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen

   Panggil installSplashScreen() di awal onCreate, sebelum
   super.onCreate(savedInstanceState). Splash akan ditutup saat aplikasi
   siap menampilkan layar pertama.

ritme_splash_preview.png adalah acuan visual 1080 × 2400 px. Resource
ic_ritme_splash.xml dan ritme_splash_branding.png digunakan oleh aplikasi.

## Google Play

Gunakan ritme_google_play_512.png untuk ikon listing. File berupa PNG RGBA sRGB
512 × 512 px dengan latar penuh. Sudut dan bayangan ditangani oleh Google Play.

## Cek di perangkat setelah integrasi

Buka dari ikon setelah aplikasi dihentikan, periksa peralihan dari layar pembuka
ke menu utama, lalu jalankan satu pengingat untuk memeriksa ikon pada status bar.
Cek bentuk ikon launcher dengan masker perangkat dan mode ikon bertema bila tersedia.
