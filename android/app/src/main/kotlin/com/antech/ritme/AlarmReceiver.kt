package com.antech.ritme

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Menerima alarm yang jatuh tempo, juga memasang ulang setelah boot. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            AlarmScheduler.ACTION_FIRE -> {
                val id = intent.getIntExtra(AlarmScheduler.EXTRA_ID, -1)
                val entry = AlarmScheduler.get(context, id) ?: return
                AlarmScheduler.forget(context, id)
                AlarmService.ring(context, entry)
            }
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED",
            -> AlarmScheduler.rearmAll(context)
        }
    }
}
