package br.com.antigravity.drogabit

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

data class ReminderItem(
    val id: Int,
    val title: String,
    val body: String,
    val hour: Int,
    val minute: Int
)

object ReminderScheduler {
    const val NOTIF_CHANNEL_ID = "drogabit_reminders"
    const val ACTION_FIRE = "br.com.antigravity.drogabit.ACTION_FIRE_REMINDER"
    const val ACTION_SNOOZE_10M = "br.com.antigravity.drogabit.ACTION_SNOOZE_10M"

    const val EXTRA_ID = "reminder_id"
    const val EXTRA_TITLE = "reminder_title"
    const val EXTRA_BODY = "reminder_body"
    const val EXTRA_HOUR = "reminder_hour"
    const val EXTRA_MINUTE = "reminder_minute"
    const val EXTRA_IS_SNOOZE = "reminder_is_snooze"

    private const val PREFS_NAME = "drogabit_reminders_store"
    private const val KEY_ITEMS_JSON = "items_json"

    fun ensureNotificationChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                NOTIF_CHANNEL_ID,
                "Lembretes de Medicamentos",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Notificações na hora exata dos seus medicamentos."
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }
    }

    fun syncAll(context: Context, items: List<ReminderItem>) {
        ensureNotificationChannel(context)
        val oldItems = loadFromPrefs(context)
        for (old in oldItems) {
            cancelAlarm(context, old.id)
        }
        saveToPrefs(context, items)
        for (item in items) {
            scheduleNextDailyOccurrence(context, item, forceTomorrow = false)
        }
    }

    fun rescheduleAllFromPrefs(context: Context) {
        ensureNotificationChannel(context)
        val items = loadFromPrefs(context)
        for (item in items) {
            scheduleNextDailyOccurrence(context, item, forceTomorrow = false)
        }
    }

    fun scheduleNextDailyOccurrence(
        context: Context,
        item: ReminderItem,
        forceTomorrow: Boolean
    ) {
        val now = Calendar.getInstance()
        val target = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, item.hour.coerceIn(0, 23))
            set(Calendar.MINUTE, item.minute.coerceIn(0, 59))
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (forceTomorrow || target.timeInMillis <= now.timeInMillis + 1500L) {
            target.add(Calendar.DAY_OF_YEAR, 1)
        }

        val intent = Intent(context, ReminderReceiver::class.java).apply {
            action = ACTION_FIRE
            putExtra(EXTRA_ID, item.id)
            putExtra(EXTRA_TITLE, item.title)
            putExtra(EXTRA_BODY, item.body)
            putExtra(EXTRA_HOUR, item.hour)
            putExtra(EXTRA_MINUTE, item.minute)
            putExtra(EXTRA_IS_SNOOZE, false)
        }

        val pending = PendingIntent.getBroadcast(
            context,
            item.id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        scheduleExact(context, target.timeInMillis, pending)
    }

    fun scheduleSnooze10Min(
        context: Context,
        id: Int,
        title: String,
        body: String
    ) {
        ensureNotificationChannel(context)
        val triggerAt = System.currentTimeMillis() + 10L * 60L * 1000L
        val snoozeRequestCode = (id and 0x3FFFFFFF) + 500000

        val intent = Intent(context, ReminderReceiver::class.java).apply {
            action = ACTION_FIRE
            putExtra(EXTRA_ID, id)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, "$body (adiado 10 min)")
            putExtra(EXTRA_IS_SNOOZE, true)
        }

        val pending = PendingIntent.getBroadcast(
            context,
            snoozeRequestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        scheduleExact(context, triggerAt, pending)
    }

    private fun scheduleExact(context: Context, triggerAtMillis: Long, pending: PendingIntent) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (alarmManager.canScheduleExactAlarms()) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pending
                    )
                } else {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pending
                    )
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pending
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pending
                )
            }
        } catch (_: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pending
                )
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
            }
        }
    }

    private fun cancelAlarm(context: Context, id: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            action = ACTION_FIRE
        }
        val pending = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pending != null) {
            alarmManager.cancel(pending)
            pending.cancel()
        }
    }

    private fun saveToPrefs(context: Context, items: List<ReminderItem>) {
        val arr = JSONArray()
        for (item in items) {
            val obj = JSONObject().apply {
                put("id", item.id)
                put("title", item.title)
                put("body", item.body)
                put("hour", item.hour)
                put("minute", item.minute)
            }
            arr.put(obj)
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ITEMS_JSON, arr.toString())
            .apply()
    }

    private fun loadFromPrefs(context: Context): List<ReminderItem> {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_ITEMS_JSON, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            val list = mutableListOf<ReminderItem>()
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                list.add(
                    ReminderItem(
                        id = o.optInt("id"),
                        title = o.optString("title"),
                        body = o.optString("body"),
                        hour = o.optInt("hour", 8),
                        minute = o.optInt("minute", 0)
                    )
                )
            }
            list
        } catch (_: Exception) {
            emptyList()
        }
    }
}
