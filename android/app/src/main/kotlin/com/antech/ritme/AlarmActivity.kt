package com.antech.ritme

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import android.widget.Button
import android.widget.TextView
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Layar alarm penuh (juga di atas layar kunci): judul kegiatan, jam, dan
 * tombol Matikan / Tunda 5 menit / Tunda 10 menit. Saat HP terkunci dan
 * pengaturan "Sembunyikan isi di layar kunci" aktif, judul diganti
 * "Ada pengingat kegiatan" (PRD §10).
 */
class AlarmActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        setContentView(R.layout.activity_alarm)

        findViewById<Button>(R.id.alarm_dismiss).setOnClickListener {
            send(AlarmService.ACTION_DISMISS, 0)
        }
        findViewById<Button>(R.id.alarm_snooze5).setOnClickListener {
            send(AlarmService.ACTION_SNOOZE, 5)
        }
        findViewById<Button>(R.id.alarm_snooze10).setOnClickListener {
            send(AlarmService.ACTION_SNOOZE, 10)
        }
    }

    override fun onResume() {
        super.onResume()
        AlarmService.onChanged = { render() }
        render()
    }

    override fun onPause() {
        AlarmService.onChanged = null
        super.onPause()
    }

    private fun render() {
        val items = AlarmService.active.toList()
        if (items.isEmpty()) {
            finish()
            return
        }
        val keyguard = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val conceal = keyguard.isKeyguardLocked && items.any { it.hide }
        findViewById<TextView>(R.id.alarm_time).text =
            SimpleDateFormat("HH.mm", Locale("id", "ID")).format(Date())
        findViewById<TextView>(R.id.alarm_title).text = when {
            conceal -> "Ada pengingat kegiatan"
            items.size == 1 -> items[0].title
            else -> "${items.size} alarm berbunyi"
        }
        findViewById<TextView>(R.id.alarm_body).text = when {
            conceal -> "Buka kunci untuk melihat judulnya"
            items.size == 1 -> items[0].body
            else -> items.joinToString("\n") { "• ${it.title} (${it.body})" }
        }
    }

    private fun send(action: String, minutes: Int) {
        startService(
            Intent(this, AlarmService::class.java).setAction(action).putExtra("minutes", minutes),
        )
        finish()
    }

    @Deprecated("Tombol kembali tidak mematikan alarm tanpa pilihan.")
    override fun onBackPressed() {
        // Abaikan: pengguna harus memilih Matikan atau Tunda.
    }
}
