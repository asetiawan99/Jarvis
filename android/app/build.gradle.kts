plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.antech.ritme"
    // flutter_local_notifications 23 mewajibkan compileSdk 37. Ini hanya SDK
    // untuk kompilasi; targetSdk tetap 36 (perilaku runtime tidak berubah).
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Desugaring diwajibkan flutter_local_notifications (java.time di Android lama).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Keputusan pengguna 29 Nov 2026: com.antech.ritme (sebelumnya
        // com.antech.jarvis). Jangan diganti lagi tanpa keputusan pemilik
        // produk: ID baru = aplikasi baru, data lokal versi lama tidak ikut.
        applicationId = "com.antech.ritme"
        // Tahap B: minSdk 26 (Android 8, kanal notifikasi bawaan), target 36.
        // Galaxy A26 dirilis dengan Android 15, jadi berada jauh di atas batas.
        minSdk = 26
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Layar pembuka RITME (Android 12+ API SplashScreen, kompatibel ke 8).
    implementation("androidx.core:core-splashscreen:1.2.0")
}
