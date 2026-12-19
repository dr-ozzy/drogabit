package br.com.antigravity.drogabit

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ReminderScheduler.ACTION_FIRE -> handleFire(context, intent)
            ReminderScheduler.ACTION_SNOOZE_10M -> handleSnooze10Min(context, intent)
            ReminderScheduler.ACTION_COMPLETE -> handleComplete(context, intent)
        }
    }

    private fun extractItem(intent: Intent): ReminderItem {
        val rawBody = intent.getStringExtra(ReminderScheduler.EXTRA_BODY)
            ?: "Confira seu medicamento no DrogaBit."
        return ReminderItem(
            id = intent.getIntExtra(ReminderScheduler.EXTRA_ID, 1),
            title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE) ?: "Hora do remédio",
            body = rawBody.replace(" (adiado 10 min)", ""),
            hour = intent.getIntExtra(ReminderScheduler.EXTRA_HOUR, 8),
            minute = intent.getIntExtra(ReminderScheduler.EXTRA_MINUTE, 0),
            treatmentId = intent.getStringExtra(ReminderScheduler.EXTRA_TREATMENT_ID) ?: "",
            treatmentName = intent.getStringExtra(ReminderScheduler.EXTRA_TREATMENT_NAME) ?: "",
            profileId = intent.getStringExtra(ReminderScheduler.EXTRA_PROFILE_ID) ?: "p_titular",
            scheduledTime = intent.getStringExtra(ReminderScheduler.EXTRA_SCHEDULED_TIME) ?: "08:00",
            dose = intent.getDoubleExtra(ReminderScheduler.EXTRA_DOSE, 1.0),
            unit = intent.getStringExtra(ReminderScheduler.EXTRA_UNIT) ?: "comprimido(s)"
        )
    }

    private fun fillExtras(target: Intent, item: ReminderItem) {
        target.putExtra(ReminderScheduler.EXTRA_ID, item.id)
        target.putExtra(ReminderScheduler.EXTRA_TITLE, item.title)
        target.putExtra(ReminderScheduler.EXTRA_BODY, item.body)
        target.putExtra(ReminderScheduler.EXTRA_HOUR, item.hour)
        target.putExtra(ReminderScheduler.EXTRA_MINUTE, item.minute)
        target.putExtra(ReminderScheduler.EXTRA_TREATMENT_ID, item.treatmentId)
        target.putExtra(ReminderScheduler.EXTRA_TREATMENT_NAME, item.treatmentName)
        target.putExtra(ReminderScheduler.EXTRA_PROFILE_ID, item.profileId)
        target.putExtra(ReminderScheduler.EXTRA_SCHEDULED_TIME, item.scheduledTime)
        target.putExtra(ReminderScheduler.EXTRA_DOSE, item.dose)
        target.putExtra(ReminderScheduler.EXTRA_UNIT, item.unit)
    }

    private fun handleFire(context: Context, intent: Intent) {
        ReminderScheduler.ensureNotificationChannel(context)

        val item = extractItem(intent)
        val displayBody = intent.getStringExtra(ReminderScheduler.EXTRA_BODY) ?: item.body
        val isSnooze = intent.getBooleanExtra(ReminderScheduler.EXTRA_IS_SNOOZE, false)

        val openAppIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            context,
            item.id,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val completeIntent = Intent(context, ReminderReceiver::class.java).apply {
            action = ReminderScheduler.ACTION_COMPLETE
            fillExtras(this, item)
        }
        val completePending = PendingIntent.getBroadcast(
            context,
            (item.id and 0x3FFFFFFF) + 600000,
            completeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeIntent = Intent(context, ReminderReceiver::class.java).apply {
            action = ReminderScheduler.ACTION_SNOOZE_10M
            fillExtras(this, item)
        }
        val snoozePending = PendingIntent.getBroadcast(
            context,
            (item.id and 0x3FFFFFFF) + 700000,
            snoozeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, ReminderScheduler.NOTIF_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_drogabit)
            .setColor(0xFF00B4D8.toInt())
            .setContentTitle(item.title)
            .setContentText(displayBody)
            .setStyle(NotificationCompat.BigTextStyle().bigText(displayBody))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(openPending)
            .addAction(
                android.R.drawable.checkbox_on_background,
                "Concluir",
                completePending
            )
            .addAction(
                android.R.drawable.ic_menu_recent_history,
                "Adiar 10 min",
                snoozePending
            )
            .build()

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(item.id, notification)

        if (!isSnooze) {
            ReminderScheduler.scheduleNextDailyOccurrence(
                context,
                item,
                forceTomorrow = true
            )
        }
    }

    private fun handleSnooze10Min(context: Context, intent: Intent) {
        val item = extractItem(intent)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(item.id)
        ReminderScheduler.scheduleSnooze10Min(context, item)
    }

    private fun handleComplete(context: Context, intent: Intent) {
        val item = extractItem(intent)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(item.id)

        if (item.treatmentId.isEmpty()) return

        try {
            val dbFile = File(context.filesDir, "drogabit_db_v1.json")
            if (!dbFile.exists()) return
            val root = JSONObject(dbFile.readText(Charsets.UTF_8))

            val now = Date()
            val dateKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(now)
            val isoNow = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).format(now)

            val logs = root.optJSONArray("logs") ?: JSONArray()
            val updatedLogs = JSONArray()
            var alreadyConfirmed = false

            for (i in 0 until logs.length()) {
                val entry = logs.optJSONObject(i) ?: continue
                val sameSlot = entry.optString("profileId") == item.profileId &&
                    entry.optString("dateKey") == dateKey &&
                    entry.optString("treatmentId") == item.treatmentId &&
                    entry.optString("scheduledTime") == item.scheduledTime
                if (sameSlot) {
                    if (entry.optString("status") == "confirmed") {
                        alreadyConfirmed = true
                    }
                } else {
                    updatedLogs.put(entry)
                }
            }

            val newLog = JSONObject().apply {
                put("id", "log_${System.currentTimeMillis()}")
                put("profileId", item.profileId)
                put("treatmentId", item.treatmentId)
                put("treatmentName", item.treatmentName.ifEmpty { item.title.replace("Hora do remédio: ", "") })
                put("category", "medication")
                put("dateKey", dateKey)
                put("scheduledTime", item.scheduledTime)
                put("status", "confirmed")
                put("resolvedAtIso", isoNow)
                put("snoozedUntilTime", JSONObject.NULL)
                put("skipReason", JSONObject.NULL)
                put("doseTaken", item.dose)
                put("unit", item.unit)
                put("injectionSiteCode", JSONObject.NULL)
                put("value1", JSONObject.NULL)
                put("value2", JSONObject.NULL)
                put("value3", JSONObject.NULL)
                put("moodScore", JSONObject.NULL)
                put("symptoms", JSONArray())
                put("notes", "")
            }
            updatedLogs.put(newLog)
            root.put("logs", updatedLogs)

            if (!alreadyConfirmed) {
                val treatments = root.optJSONArray("treatments")
                if (treatments != null) {
                    for (i in 0 until treatments.length()) {
                        val t = treatments.optJSONObject(i) ?: continue
                        if (t.optString("id") == item.treatmentId && t.optBoolean("trackInventory", false)) {
                            val current = t.optDouble("currentStock", 0.0)
                            val nextStock = (current - item.dose).coerceAtLeast(0.0)
                            t.put("currentStock", nextStock)
                            break
                        }
                    }
                }
            }

            dbFile.writeText(root.toString(2), Charsets.UTF_8)
        } catch (_: Exception) {
            // Falha silenciosa para nao travar o BroadcastReceiver
        }
    }
}
