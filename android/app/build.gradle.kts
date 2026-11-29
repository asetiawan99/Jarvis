import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kunci rilis RITME (dibuat dan disimpan pemilik produk; TIDAK di-commit).
// android/key.properties berisi storeFile, storePassword, keyAlias,
// keyPassword. Lihat docs/RILIS.md.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) load(FileInputStream(keystorePropertiesFile))
}
val hasReleaseKey = keystorePropertiesFile.exists()

// Hanya untuk memeriksa build rilis tanpa kunci (R8, ukuran): -Pritme.debugSigning=true.
// APK hasilnya bertanda tangan debug dan TIDAK boleh didistribusikan.
val allowDebugSigning = (project.findProperty("ritme.debugSigning") as String?) == "true"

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

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = when {
                hasReleaseKey -> signingConfigs.getByName("release")
                allowDebugSigning -> signingConfigs.getByName("debug")
                else -> null
            }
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

// Build rilis tanpa kunci rilis ditolak, agar tidak ada APK rilis yang
// tanpa sengaja bertanda tangan kunci debug.
gradle.taskGraph.whenReady {
    val releaseTask = allTasks.any {
        it.project == project &&
            (it.name.startsWith("assemble") || it.name.startsWith("bundle")) &&
            it.name.endsWith("Release")
    }
    if (releaseTask && !hasReleaseKey && !allowDebugSigning) {
        throw GradleException(
            "android/key.properties tidak ditemukan: build rilis RITME wajib " +
                "memakai kunci rilis. Lihat docs/RILIS.md.",
        )
    }
}
