package br.com.antigravity.drogabit

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ReminderScheduler.ACTION_FIRE -> handleFire(context, intent)
            ReminderScheduler.ACTION_SNOOZE_10M -> handleSnooze10Min(context, intent)
        }
    }

    private fun handleFire(context: Context, intent: Intent) {
        ReminderScheduler.ensureNotificationChannel(context)

        val id = intent.getIntExtra(ReminderScheduler.EXTRA_ID, 1)
        val title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE) ?: "Hora do remédio"
        val body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY) ?: "Confira seu medicamento no DrogaBit."
        val hour = intent.getIntExtra(ReminderScheduler.EXTRA_HOUR, 8)
        val minute = intent.getIntExtra(ReminderScheduler.EXTRA_MINUTE, 0)
        val isSnooze = intent.getBooleanExtra(ReminderScheduler.EXTRA_IS_SNOOZE, false)

        val openAppIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            context,
            id,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeIntent = Intent(context, ReminderReceiver::class.java).apply {
            action = ReminderScheduler.ACTION_SNOOZE_10M
            putExtra(ReminderScheduler.EXTRA_ID, id)
            putExtra(ReminderScheduler.EXTRA_TITLE, title)
            putExtra(ReminderScheduler.EXTRA_BODY, body.replace(" (adiado 10 min)", ""))
        }
        val snoozePending = PendingIntent.getBroadcast(
            context,
            (id and 0x3FFFFFFF) + 700000,
            snoozeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, ReminderScheduler.NOTIF_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(openPending)
            .addAction(
                android.R.drawable.ic_menu_recent_history,
                "Adiar 10 min",
                snoozePending
            )
            .build()

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(id, notification)

        if (!isSnooze) {
            ReminderScheduler.scheduleNextDailyOccurrence(
                context,
                ReminderItem(id = id, title = title, body = body, hour = hour, minute = minute),
                forceTomorrow = true
            )
        }
    }

    private fun handleSnooze10Min(context: Context, intent: Intent) {
        val id = intent.getIntExtra(ReminderScheduler.EXTRA_ID, 1)
        val title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE) ?: "Hora do remédio"
        val body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY) ?: "Confira seu medicamento no DrogaBit."

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(id)

        ReminderScheduler.scheduleSnooze10Min(context, id, title, body)
    }
}
