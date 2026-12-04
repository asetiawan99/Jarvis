package com.antech.ritme

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Widget layar utama "Berikutnya" (RITME). Membaca daftar kegiatan yang
 * ditulis aplikasi ke files/widget_agenda.json, memilih yang belum lewat
 * menurut jam saat ini, dan menjadwalkan pembaruan saat kegiatan teratas
 * selesai. Tidak membaca database dan tidak memakai jaringan.
 */
class AgendaWidget : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        render(context, manager, ids)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH ||
            intent.action == Intent.ACTION_TIME_CHANGED ||
            intent.action == Intent.ACTION_TIMEZONE_CHANGED ||
            intent.action == Intent.ACTION_DATE_CHANGED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            refreshAll(context)
        }
    }

    data class Item(
        val title: String,
        val start: Long,
        val end: Long?,
        val allDay: Boolean,
        val category: String,
        /** Nama kategori dari aplikasi (bisa diubah pengguna). */
        val categoryLabel: String,
        /** Warna teks kategori (ARGB), null untuk versi file lama. */
        val color: Int?,
    )

    companion object {
        const val ACTION_REFRESH = "com.antech.ritme.widget.REFRESH"
        private const val FILE = "widget_agenda.json"
        private val locale = Locale("id", "ID")

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, AgendaWidget::class.java))
            if (ids.isNotEmpty()) render(context, manager, ids)
        }

        private fun load(context: Context): List<Item> {
            val file = File(context.filesDir, FILE)
            if (!file.exists()) return emptyList()
            return try {
                val json = JSONObject(file.readText())
                val arr = json.getJSONArray("items")
                (0 until arr.length()).map { i ->
                    val o = arr.getJSONObject(i)
                    Item(
                        title = o.getString("title"),
                        start = o.getLong("start"),
                        end = if (o.isNull("end")) null else o.getLong("end"),
                        allDay = o.optBoolean("allDay"),
                        category = o.optString("category"),
                        categoryLabel = o.optString("categoryLabel"),
                        color = if (o.isNull("color")) null else o.optLong("color").toInt(),
                    )
                }
            } catch (e: Exception) {
                emptyList()
            }
        }

        private fun startOfDay(ms: Long): Long {
            val c = Calendar.getInstance()
            c.timeInMillis = ms
            c.set(Calendar.HOUR_OF_DAY, 0)
            c.set(Calendar.MINUTE, 0)
            c.set(Calendar.SECOND, 0)
            c.set(Calendar.MILLISECOND, 0)
            return c.timeInMillis
        }

        /** Belum lewat: seharian = hari ini atau nanti; berjam = belum selesai. */
        private fun upcoming(items: List<Item>, now: Long): List<Item> {
            val today = startOfDay(now)
            return items.filter {
                if (it.allDay) startOfDay(it.start) >= today
                else (it.end ?: it.start) >= now
            }
        }

        private fun dayLabel(ms: Long, now: Long): String {
            val diff = ((startOfDay(ms) - startOfDay(now)) / 86_400_000L).toInt()
            return when (diff) {
                0 -> "Hari ini"
                1 -> "Besok"
                else -> SimpleDateFormat("EEE, d MMM", locale).format(Date(ms))
            }
        }

        private fun hm(ms: Long) = SimpleDateFormat("HH.mm", locale).format(Date(ms))

        private fun timeLabel(item: Item): String = when {
            item.allDay -> "Tanpa jam"
            item.end != null -> "${hm(item.start)}–${hm(item.end)}"
            else -> hm(item.start)
        }

        private fun categoryLabel(item: Item) = item.categoryLabel.ifEmpty {
            when (item.category) {
                "kuliah" -> "Kuliah"
                "pekerjaan" -> "Pekerjaan"
                else -> "Pribadi"
            }
        }

        private val rowIds = listOf(
            Triple(R.id.row1, R.id.row1_time, R.id.row1_title),
            Triple(R.id.row2, R.id.row2_time, R.id.row2_title),
            Triple(R.id.row3, R.id.row3_time, R.id.row3_title),
        )

        fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val now = System.currentTimeMillis()
            val items = upcoming(load(context), now)
            val views = RemoteViews(context.packageName, R.layout.widget_agenda)

            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (open != null) {
                val pi = PendingIntent.getActivity(
                    context, 0, open,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                views.setOnClickPendingIntent(R.id.widget_root, pi)
            }

            val first = items.firstOrNull()
            if (first == null) {
                views.setViewVisibility(R.id.next_block, View.GONE)
                views.setViewVisibility(R.id.empty_text, View.VISIBLE)
                views.setTextViewText(
                    R.id.empty_text,
                    "Tidak ada kegiatan berikutnya. Ketuk untuk membuka RITME.",
                )
            } else {
                views.setViewVisibility(R.id.next_block, View.VISIBLE)
                views.setViewVisibility(R.id.empty_text, View.GONE)
                views.setTextViewText(
                    R.id.next_when,
                    "${dayLabel(first.start, now)} · ${timeLabel(first)}",
                )
                views.setTextViewText(R.id.next_title, first.title)
                views.setTextViewText(R.id.next_category, "● " + categoryLabel(first))
                first.color?.let { views.setTextColor(R.id.next_category, it) }
            }
            val rest = items.drop(1)
            rowIds.forEachIndexed { i, (row, time, title) ->
                val item = rest.getOrNull(i)
                if (item == null) {
                    views.setViewVisibility(row, View.GONE)
                } else {
                    views.setViewVisibility(row, View.VISIBLE)
                    val day = dayLabel(item.start, now)
                    views.setTextViewText(
                        time,
                        if (day == "Hari ini") timeLabel(item) else "$day ${timeLabel(item)}",
                    )
                    views.setTextViewText(title, item.title)
                }
            }
            manager.updateAppWidget(ids, views)
            scheduleNext(context, items, now)
        }

        /** Perbarui lagi saat kegiatan teratas selesai/mulai atau ganti hari. */
        private fun scheduleNext(context: Context, items: List<Item>, now: Long) {
            val candidates = mutableListOf(startOfDay(now) + 86_400_000L + 60_000L)
            items.firstOrNull()?.let { f ->
                if (!f.allDay) {
                    if (f.start > now) candidates.add(f.start + 1_000L)
                    candidates.add((f.end ?: f.start) + 60_000L)
                }
            }
            val at = candidates.filter { it > now }.minOrNull() ?: return
            val intent = Intent(context, AgendaWidget::class.java).setAction(ACTION_REFRESH)
            val pi = PendingIntent.getBroadcast(
                context, 1, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            // Tidak presisi: cukup untuk tampilan, hemat baterai.
            am.set(AlarmManager.RTC, at, pi)
        }
    }
}
