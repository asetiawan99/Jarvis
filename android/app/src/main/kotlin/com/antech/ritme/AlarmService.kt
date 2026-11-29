package com.antech.ritme

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Membunyikan alarm RITME: nada alarm HP lewat volume alarm (tetap terdengar
 * saat HP senyap/getar), getar, dan layar alarm penuh. Berbunyi sampai
 * pengguna menekan Matikan/Tunda, paling lama [MAX_RING_MS] (10 menit,
 * keputusan pengguna 30 Nov 2026); setelah itu berhenti dan muncul
 * notifikasi "Alarm tidak dimatikan".
 */
class AlarmService : Service() {

    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { onTimeout() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_RING -> {
                val entry = AlarmScheduler.Entry(
                    id = intent.getIntExtra("id", 0),
                    at = intent.getLongExtra("at", System.currentTimeMillis()),
                    title = intent.getStringExtra("title") ?: "",
                    body = intent.getStringExtra("body") ?: "",
                    payload = intent.getStringExtra("payload") ?: "",
                    hide = intent.getBooleanExtra("hide", true),
                )
                active.removeAll { it.id == entry.id }
                active.add(entry)
                goForeground()
                startSound()
                handler.removeCallbacks(timeout)
                handler.postDelayed(timeout, MAX_RING_MS)
                notifyChanged()
            }
            ACTION_DISMISS -> stopAll()
            ACTION_SNOOZE -> {
                val minutes = intent.getIntExtra("minutes", 5)
                val until = System.currentTimeMillis() + minutes * 60_000L
                for (e in active.toList()) {
                    AlarmScheduler.schedule(this, e.copy(at = until))
                    if (e.payload.isNotEmpty()) {
                        AlarmScheduler.recordSnooze(this, e.payload, until)
                    }
                }
                stopAll()
            }
            else -> if (active.isEmpty()) stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun goForeground() {
        val notification = buildNotification()
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
            AlarmScheduler.canScheduleExact(this)
        ) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
        } else {
            0
        }
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, type)
    }

    private fun buildNotification(): Notification {
        ensureChannels(this)
        val first = active.lastOrNull()
        val count = active.size
        val title = when {
            first == null -> "Alarm RITME"
            count > 1 -> "$count alarm berbunyi"
            else -> first.title
        }
        val body = if (count > 1) active.joinToString(" · ") { it.title } else first?.body ?: ""
        val hide = active.any { it.hide }
        val full = PendingIntent.getActivity(
            this, 0,
            Intent(this, AlarmActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_USER_ACTION),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val publicVersion = NotificationCompat.Builder(this, CHANNEL_RINGING)
            .setSmallIcon(R.drawable.ic_ritme_notification)
            .setContentTitle("Ada pengingat kegiatan")
            .setContentText("Buka kunci untuk melihat")
            .build()
        return NotificationCompat.Builder(this, CHANNEL_RINGING)
            .setSmallIcon(R.drawable.ic_ritme_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setOngoing(true)
            .setAutoCancel(false)
            // Jangan setSilent: Android menekan layar penuh untuk notifikasi
            // "senyap". Kanal alarm_berbunyi sudah tanpa suara/getar; nada
            // diputar sendiri lewat volume alarm.
            .setOnlyAlertOnce(true)
            .setVisibility(
                if (hide) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC,
            )
            .setPublicVersion(publicVersion)
            .setFullScreenIntent(full, true)
            .setContentIntent(full)
            .addAction(0, "Matikan", serviceIntent(this, ACTION_DISMISS, 1))
            .addAction(0, "Tunda 5 menit", serviceIntent(this, ACTION_SNOOZE, 2, 5))
            .addAction(0, "Tunda 10 menit", serviceIntent(this, ACTION_SNOOZE, 3, 10))
            .build()
    }

    private fun startSound() {
        if (player == null) {
            val uri = RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            try {
                player = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build(),
                    )
                    setDataSource(this@AlarmService, uri)
                    isLooping = true
                    setWakeMode(this@AlarmService, PowerManager.PARTIAL_WAKE_LOCK)
                    prepare()
                    start()
                }
            } catch (e: Exception) {
                player?.release()
                player = null
            }
        }
        if (vibrator == null) {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            val pattern = longArrayOf(0, 800, 600)
            @Suppress("DEPRECATION")
            vibrator?.vibrate(
                VibrationEffect.createWaveform(pattern, 0),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
        }
        if (wakeLock == null) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "ritme:alarm").apply {
                acquire(MAX_RING_MS + 60_000L)
            }
        }
    }

    private fun stopSound() {
        try {
            player?.stop()
        } catch (e: Exception) {
        }
        player?.release()
        player = null
        vibrator?.cancel()
        vibrator = null
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    private fun onTimeout() {
        val missed = active.toList()
        stopAll()
        if (missed.isEmpty()) return
        ensureChannels(this)
        val open = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(this, 9, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val hide = missed.any { it.hide }
        val text = missed.joinToString(" · ") { it.title }
        val n = NotificationCompat.Builder(this, CHANNEL_MISSED)
            .setSmallIcon(R.drawable.ic_ritme_notification)
            .setContentTitle("Alarm tidak dimatikan")
            .setContentText(text)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(
                if (hide) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC,
            )
            .setPublicVersion(
                NotificationCompat.Builder(this, CHANNEL_MISSED)
                    .setSmallIcon(R.drawable.ic_ritme_notification)
                    .setContentTitle("Alarm tidak dimatikan")
                    .build(),
            )
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            nm.notify(MISSED_NOTIFICATION_ID, n)
        } catch (e: SecurityException) {
        }
    }

    private fun stopAll() {
        handler.removeCallbacks(timeout)
        active.clear()
        stopSound()
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
        notifyChanged()
    }

    override fun onDestroy() {
        handler.removeCallbacks(timeout)
        stopSound()
        super.onDestroy()
    }

    companion object {
        const val ACTION_RING = "com.antech.ritme.alarm.RING"
        const val ACTION_DISMISS = "com.antech.ritme.alarm.DISMISS"
        const val ACTION_SNOOZE = "com.antech.ritme.alarm.SNOOZE"
        const val CHANNEL_RINGING = "alarm_berbunyi"
        const val CHANNEL_MISSED = "alarm_terlewat"
        const val NOTIFICATION_ID = 7001
        const val MISSED_NOTIFICATION_ID = 7002
        const val MAX_RING_MS = 10 * 60_000L

        /** Alarm yang sedang berbunyi (dibaca layar alarm). */
        val active = mutableListOf<AlarmScheduler.Entry>()

        /** Dipanggil saat daftar alarm berubah (layar alarm menutup diri). */
        var onChanged: (() -> Unit)? = null

        private fun notifyChanged() {
            Handler(Looper.getMainLooper()).post { onChanged?.invoke() }
        }

        fun ring(context: Context, entry: AlarmScheduler.Entry) {
            val intent = Intent(context, AlarmService::class.java)
                .setAction(ACTION_RING)
                .putExtra("id", entry.id)
                .putExtra("at", entry.at)
                .putExtra("title", entry.title)
                .putExtra("body", entry.body)
                .putExtra("payload", entry.payload)
                .putExtra("hide", entry.hide)
            ContextCompat.startForegroundService(context, intent)
        }

        fun serviceIntent(context: Context, action: String, code: Int, minutes: Int = 0): PendingIntent =
            PendingIntent.getService(
                context, code,
                Intent(context, AlarmService::class.java).setAction(action).putExtra("minutes", minutes),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        fun ensureChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_RINGING) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(CHANNEL_RINGING, "Alarm berbunyi", NotificationManager.IMPORTANCE_HIGH).apply {
                        description = "Layar alarm kegiatan berjenis Alarm. Nada diputar lewat volume alarm."
                        setSound(null, null)
                        enableVibration(false)
                    },
                )
            }
            if (nm.getNotificationChannel(CHANNEL_MISSED) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(CHANNEL_MISSED, "Alarm tidak dimatikan", NotificationManager.IMPORTANCE_DEFAULT).apply {
                        description = "Alarm yang berhenti sendiri setelah 10 menit."
                    },
                )
            }
        }
    }
}
