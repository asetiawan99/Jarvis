package com.antech.ritme

import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.PowerManager
import android.os.StatFs
import android.provider.Settings
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Kanal kecil untuk layar Kesiapan pengingat (PRD §10, UI-12):
 * status optimasi baterai dan pintasan ke pengaturan sistem.
 * Tidak membaca atau mengirim isi kegiatan.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Layar pembuka RITME (Poros di atas ivory) sampai Flutter siap.
        installSplashScreen()
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "requestIgnoreBatteryOptimizations" ->
                        result.success(requestIgnoreBatteryOptimizations())
                    "openNotificationSettings" -> result.success(
                        open(
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        )
                    )
                    "openAppSettings" -> result.success(
                        open(
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                .setData(Uri.parse("package:$packageName"))
                        )
                    )
                    // AI Lokal: ruang kosong sebelum mengunduh model.
                    "freeBytes" -> {
                        val path = call.argument<String>("path") ?: filesDir.path
                        try {
                            result.success(StatFs(path).availableBytes)
                        } catch (e: IllegalArgumentException) {
                            result.error("statfs", e.message, null)
                        }
                    }
                    // AI Lokal: SHA-256 file model di thread latar.
                    "sha256File" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("args", "path kosong", null)
                        } else {
                            Thread {
                                try {
                                    val hex = sha256(File(path))
                                    runOnUiThread { result.success(hex) }
                                } catch (e: Exception) {
                                    runOnUiThread { result.error("sha256", e.message, null) }
                                }
                            }.start()
                        }
                    }
                    // Widget "Berikutnya": file isi sudah ditulis Dart.
                    "updateAgendaWidget" -> {
                        AgendaWidget.refreshAll(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @SuppressLint("BatteryLife")
    private fun requestIgnoreBatteryOptimizations(): Boolean {
        val direct = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            .setData(Uri.parse("package:$packageName"))
        return open(direct) || open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        FileInputStream(file).use { input ->
            val buffer = ByteArray(1 shl 20)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                digest.update(buffer, 0, n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private fun open(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (e: ActivityNotFoundException) {
        false
    } catch (e: SecurityException) {
        false
    }

    companion object {
        const val CHANNEL = "com.antech.ritme/device"
    }
}
