package com.antech.ritme

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Alarm RITME (keputusan pengguna 30 Nov 2026): kegiatan berjenis "Alarm"
 * dijadwalkan sebagai alarm jam Android (setAlarmClock) lalu dibunyikan
 * oleh [AlarmService] lewat volume alarm, sehingga tetap berbunyi saat HP
 * senyap atau getar. Daftar alarm disimpan agar bisa dipasang ulang
 * setelah HP dinyalakan ulang atau aplikasi diperbarui.
 */
object AlarmScheduler {
    private const val PREFS = "ritme_alarms"
    private const val KEY = "alarms"
    const val ACTION_FIRE = "com.antech.ritme.alarm.FIRE"
    const val EXTRA_ID = "id"

    data class Entry(
        val id: Int,
        val at: Long,
        val title: String,
        val body: String,
        val payload: String,
        val hide: Boolean,
    ) {
        fun toJson(): JSONObject = JSONObject()
            .put("id", id)
            .put("at", at)
            .put("title", title)
            .put("body", body)
            .put("payload", payload)
            .put("hide", hide)

        companion object {
            fun fromJson(o: JSONObject) = Entry(
                id = o.getInt("id"),
                at = o.getLong("at"),
                title = o.optString("title"),
                body = o.optString("body"),
                payload = o.optString("payload"),
                hide = o.optBoolean("hide", true),
            )
        }
    }

    @Synchronized
    fun load(context: Context): MutableMap<Int, Entry> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY, null) ?: return mutableMapOf()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length())
                .map { Entry.fromJson(arr.getJSONObject(it)) }
                .associateBy { it.id }
                .toMutableMap()
        } catch (e: Exception) {
            mutableMapOf()
        }
    }

    @Synchronized
    private fun save(context: Context, entries: Map<Int, Entry>) {
        val arr = JSONArray()
        entries.values.forEach { arr.put(it.toJson()) }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY, arr.toString()).apply()
    }

    fun get(context: Context, id: Int): Entry? = load(context)[id]

    private fun firePendingIntent(context: Context, id: Int, flags: Int): PendingIntent? {
        val intent = Intent(context, AlarmReceiver::class.java)
            .setAction(ACTION_FIRE)
            .putExtra(EXTRA_ID, id)
        return PendingIntent.getBroadcast(
            context, id, intent, flags or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    fun schedule(context: Context, entry: Entry) {
        val entries = load(context)
        entries[entry.id] = entry
        save(context, entries)
        arm(context, entry)
    }

    private fun arm(context: Context, entry: Entry) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val fire = firePendingIntent(context, entry.id, PendingIntent.FLAG_UPDATE_CURRENT)!!
        val show = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?.let {
                PendingIntent.getActivity(
                    context, entry.id, it,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
            }
        try {
            if (canScheduleExact(context)) {
                // Alarm jam: tepat waktu walau Doze, ikon alarm di status bar.
                am.setAlarmClock(AlarmManager.AlarmClockInfo(entry.at, show), fire)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, entry.at, fire)
            }
        } catch (e: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, entry.at, fire)
        }
    }

    fun cancel(context: Context, id: Int) {
        val entries = load(context)
        if (entries.remove(id) != null) save(context, entries)
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        firePendingIntent(context, id, PendingIntent.FLAG_NO_CREATE)?.let {
            am.cancel(it)
            it.cancel()
        }
    }

    /** Hapus catatan alarm yang sudah berbunyi (tanpa membatalkan). */
    fun forget(context: Context, id: Int) {
        val entries = load(context)
        if (entries.remove(id) != null) save(context, entries)
    }

    /** Pasang ulang semua alarm yang belum lewat (boot, pembaruan aplikasi). */
    fun rearmAll(context: Context) {
        val now = System.currentTimeMillis()
        val entries = load(context)
        val stale = entries.values.filter { it.at < now - 60_000L }
        stale.forEach { entries.remove(it.id) }
        if (stale.isNotEmpty()) save(context, entries)
        entries.values.forEach { arm(context, it) }
    }

    // ------------------------------------------------ tindakan untuk Dart

    private const val ACTIONS_FILE = "alarm_actions.json"

    /** Mencatat tunda dari layar alarm; aplikasi menerapkannya ke agenda. */
    @Synchronized
    fun recordSnooze(context: Context, payload: String, until: Long) {
        val file = File(context.filesDir, ACTIONS_FILE)
        val arr = try {
            if (file.exists()) JSONArray(file.readText()) else JSONArray()
        } catch (e: Exception) {
            JSONArray()
        }
        arr.put(JSONObject().put("type", "snooze").put("payload", payload).put("until", until))
        file.writeText(arr.toString())
    }

    /** Mengambil lalu mengosongkan tindakan yang belum diterapkan. */
    @Synchronized
    fun takeActions(context: Context): String {
        val file = File(context.filesDir, ACTIONS_FILE)
        if (!file.exists()) return "[]"
        val text = try {
            file.readText()
        } catch (e: Exception) {
            "[]"
        }
        file.delete()
        return text
    }
}
