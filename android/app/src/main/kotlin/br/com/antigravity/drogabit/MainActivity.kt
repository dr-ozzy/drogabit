package br.com.antigravity.drogabit

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

class MainActivity : FlutterActivity() {
    private val channelName = "br.com.antigravity.drogabit/native"
    private val notifChannelId = "drogabit_reminders"
    private val authRequestCode = 2002
    private var pendingAuthResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureNotificationChannel()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStorageDir" -> {
                        result.success(applicationContext.filesDir.absolutePath)
                    }
                    "getUpdateCacheDir" -> {
                        val dir = File(applicationContext.cacheDir, "updates")
                        if (!dir.exists()) dir.mkdirs()
                        result.success(dir.absolutePath)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        val apkFile = File(path)
                        if (!apkFile.exists()) {
                            result.success("NOT_FOUND")
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            try {
                                val permIntent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(permIntent)
                                result.success("PERMISSION_REQUIRED")
                            } catch (e: Exception) {
                                result.success("ERROR")
                            }
                        } else {
                            try {
                                val uri = FileProvider.getUriForFile(
                                    this,
                                    "$packageName.fileprovider",
                                    apkFile
                                )
                                val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(uri, "application/vnd.android.package-archive")
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(installIntent)
                                result.success("OK")
                            } catch (e: Exception) {
                                result.success("ERROR")
                            }
                        }
                    }
                    "getAppVersion" -> {
                        try {
                            val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                packageManager.getPackageInfo(
                                    packageName,
                                    PackageManager.PackageInfoFlags.of(0)
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getPackageInfo(packageName, 0)
                            }
                            result.success(pkgInfo.versionName ?: "1.3.0")
                        } catch (e: Exception) {
                            result.success("1.3.0")
                        }
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        if (url.startsWith("https://github.com/dr-ozzy/drogabit/")) {
                            try {
                                val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(viewIntent)
                                result.success(true)
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    "getUpdatePrefs" -> {
                        val prefs = getSharedPreferences("drogabit_update_prefs", Context.MODE_PRIVATE)
                        result.success(
                            mapOf(
                                "lastCheckMs" to prefs.getLong("last_check_ms", 0L),
                                "dismissedVersion" to (prefs.getString("dismissed_version", "") ?: "")
                            )
                        )
                    }
                    "saveUpdatePrefs" -> {
                        val prefs = getSharedPreferences("drogabit_update_prefs", Context.MODE_PRIVATE)
                        val editor = prefs.edit()
                        val lastCheckMs = call.argument<Number>("lastCheckMs")?.toLong()
                        val dismissedVersion = call.argument<String>("dismissedVersion")
                        if (lastCheckMs != null) editor.putLong("last_check_ms", lastCheckMs)
                        if (dismissedVersion != null) editor.putString("dismissed_version", dismissedVersion)
                        editor.apply()
                        result.success(true)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (ContextCompat.checkSelfPermission(
                                    this,
                                    Manifest.permission.POST_NOTIFICATIONS
                                ) != PackageManager.PERMISSION_GRANTED
                            ) {
                                ActivityCompat.requestPermissions(
                                    this,
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    1001
                                )
                            }
                        }
                        result.success(true)
                    }
                    "showNotification" -> {
                        val id = call.argument<Int>("id") ?: 1
                        val title = call.argument<String>("title") ?: "Lembrete DrogaBit"
                        val body = call.argument<String>("body") ?: "Hora do seu cuidado de saúde."
                        val shown = postLocalNotification(id, title, body)
                        result.success(shown)
                    }
                    "syncReminders" -> {
                        try {
                            val rawList = call.argument<List<Map<String, Any?>>>("items") ?: emptyList()
                            val items = rawList.mapNotNull { m ->
                                val id = (m["id"] as? Number)?.toInt() ?: return@mapNotNull null
                                val title = m["title"]?.toString() ?: "Hora do remédio"
                                val body = m["body"]?.toString() ?: "Confira seu medicamento no DrogaBit."
                                val hour = (m["hour"] as? Number)?.toInt() ?: 8
                                val minute = (m["minute"] as? Number)?.toInt() ?: 0
                                val treatmentId = m["treatmentId"]?.toString() ?: ""
                                val treatmentName = m["treatmentName"]?.toString() ?: ""
                                val profileId = m["profileId"]?.toString() ?: "p_titular"
                                val scheduledTime = m["scheduledTime"]?.toString() ?: "08:00"
                                val dose = (m["dose"] as? Number)?.toDouble() ?: 1.0
                                val unit = m["unit"]?.toString() ?: "comprimido(s)"
                                ReminderItem(
                                    id = id,
                                    title = title,
                                    body = body,
                                    hour = hour,
                                    minute = minute,
                                    treatmentId = treatmentId,
                                    treatmentName = treatmentName,
                                    profileId = profileId,
                                    scheduledTime = scheduledTime,
                                    dose = dose,
                                    unit = unit
                                )
                            }
                            ReminderScheduler.syncAll(applicationContext, items)
                            result.success(items.size)
                        } catch (e: Exception) {
                            result.success(0)
                        }
                    }
                    "snoozeReminder10Min" -> {
                        try {
                            val id = call.argument<Int>("id") ?: 1
                            val title = call.argument<String>("title") ?: "Hora do remédio"
                            val body = call.argument<String>("body") ?: "Confira seu medicamento no DrogaBit."
                            val treatmentId = call.argument<String>("treatmentId") ?: ""
                            val treatmentName = call.argument<String>("treatmentName") ?: ""
                            val profileId = call.argument<String>("profileId") ?: "p_titular"
                            val scheduledTime = call.argument<String>("scheduledTime") ?: "08:00"
                            val dose = (call.argument<Number>("dose"))?.toDouble() ?: 1.0
                            val unit = call.argument<String>("unit") ?: "comprimido(s)"
                            ReminderScheduler.scheduleSnooze10Min(
                                applicationContext,
                                ReminderItem(
                                    id = id,
                                    title = title,
                                    body = body,
                                    hour = 8,
                                    minute = 0,
                                    treatmentId = treatmentId,
                                    treatmentName = treatmentName,
                                    profileId = profileId,
                                    scheduledTime = scheduledTime,
                                    dose = dose,
                                    unit = unit
                                )
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "shareText" -> {
                        val title = call.argument<String>("title") ?: "Relatório DrogaBit"
                        val content = call.argument<String>("content") ?: ""
                        val sendIntent = Intent().apply {
                            action = Intent.ACTION_SEND
                            putExtra(Intent.EXTRA_SUBJECT, title)
                            putExtra(Intent.EXTRA_TEXT, content)
                            type = "text/plain"
                        }
                        val shareIntent = Intent.createChooser(sendIntent, title)
                        startActivity(shareIntent)
                        result.success(true)
                    }
                    "authenticateDevice" -> {
                        val title = call.argument<String>("title") ?: "Desbloquear Cofre DrogaBit"
                        val desc = call.argument<String>("description")
                            ?: "Confirme sua biometria ou PIN do aparelho"
                        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                        if (!km.isDeviceSecure) {
                            // Dispositivo sem bloqueio de tela configurado: libera para usar o PIN interno
                            result.success(true)
                        } else {
                            @Suppress("DEPRECATION")
                            val intent = km.createConfirmDeviceCredentialIntent(title, desc)
                            if (intent != null) {
                                pendingAuthResult = result
                                @Suppress("DEPRECATION")
                                startActivityForResult(intent, authRequestCode)
                            } else {
                                result.success(true)
                            }
                        }
                    }
                    "encryptAesGcm" -> {
                        try {
                            val plainText = call.argument<String>("plainText") ?: ""
                            val password = call.argument<String>("password") ?: ""
                            val encrypted = encryptWithAes256Gcm(plainText, password)
                            result.success(encrypted)
                        } catch (e: Exception) {
                            result.error("CRYPTO_ERR", e.message, null)
                        }
                    }
                    "decryptAesGcm" -> {
                        try {
                            val payload = call.argument<String>("payload") ?: ""
                            val password = call.argument<String>("password") ?: ""
                            val decrypted = decryptWithAes256Gcm(payload, password)
                            result.success(decrypted)
                        } catch (e: Exception) {
                            result.error("CRYPTO_ERR", "Senha incorreta ou arquivo corrompido", null)
                        }
                    }
                    "hashPin" -> {
                        try {
                            val pin = call.argument<String>("pin") ?: ""
                            if (pin.trim().length < 4) {
                                result.error("PIN_ERR", "PIN deve ter ao menos 4 dígitos", null)
                            } else {
                                result.success(hashPinWithPbkdf2(pin.trim()))
                            }
                        } catch (e: Exception) {
                            result.error("CRYPTO_ERR", e.message, null)
                        }
                    }
                    "verifyPin" -> {
                        try {
                            val pin = call.argument<String>("pin") ?: ""
                            val storedHash = call.argument<String>("storedHash") ?: ""
                            result.success(verifyPinWithPbkdf2(pin.trim(), storedHash))
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "getSecurityAudit" -> {
                        try {
                            val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                packageManager.getPackageInfo(
                                    packageName,
                                    PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong())
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
                            }
                            val perms = pkgInfo.requestedPermissions?.toList() ?: emptyList()
                            result.success(
                                mapOf(
                                    "packageName" to packageName,
                                    "permissions" to perms,
                                    "hasInternet" to perms.contains("android.permission.INTERNET"),
                                    "hasLocation" to (perms.contains("android.permission.ACCESS_FINE_LOCATION") ||
                                            perms.contains("android.permission.ACCESS_COARSE_LOCATION")),
                                    "hasAdId" to perms.contains("com.google.android.gms.permission.AD_ID")
                                )
                            )
                        } catch (e: Exception) {
                            result.success(
                                mapOf(
                                    "packageName" to packageName,
                                    "permissions" to listOf("android.permission.POST_NOTIFICATIONS", "android.permission.VIBRATE"),
                                    "hasInternet" to false,
                                    "hasLocation" to false,
                                    "hasAdId" to false
                                )
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == authRequestCode) {
            val res = pendingAuthResult
            pendingAuthResult = null
            res?.success(resultCode == Activity.RESULT_OK)
        }
    }

    private fun encryptWithAes256Gcm(plainText: String, password: String): String {
        val random = SecureRandom()
        val salt = ByteArray(16)
        val iv = ByteArray(12)
        random.nextBytes(salt)
        random.nextBytes(iv)

        val spec = PBEKeySpec(password.toCharArray(), salt, 65536, 256)
        val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
        val keyBytes = factory.generateSecret(spec).encoded
        val secretKey = SecretKeySpec(keyBytes, "AES")

        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, secretKey, GCMParameterSpec(128, iv))
        val cipherBytes = cipher.doFinal(plainText.toByteArray(Charsets.UTF_8))

        val saltB64 = Base64.encodeToString(salt, Base64.NO_WRAP)
        val ivB64 = Base64.encodeToString(iv, Base64.NO_WRAP)
        val dataB64 = Base64.encodeToString(cipherBytes, Base64.NO_WRAP)
        return "DROGABIT_AES256GCM_V1:$saltB64:$ivB64:$dataB64"
    }

    private fun decryptWithAes256Gcm(payload: String, password: String): String {
        val trimmed = payload.trim()
        val parts = trimmed.split(":")
        require(parts.size == 4 && parts[0] == "DROGABIT_AES256GCM_V1") {
            "Formato de backup criptografado inválido."
        }
        val salt = Base64.decode(parts[1], Base64.NO_WRAP)
        val iv = Base64.decode(parts[2], Base64.NO_WRAP)
        val cipherBytes = Base64.decode(parts[3], Base64.NO_WRAP)

        val spec = PBEKeySpec(password.toCharArray(), salt, 65536, 256)
        val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
        val keyBytes = factory.generateSecret(spec).encoded
        val secretKey = SecretKeySpec(keyBytes, "AES")

        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, secretKey, GCMParameterSpec(128, iv))
        val plainBytes = cipher.doFinal(cipherBytes)
        return String(plainBytes, Charsets.UTF_8)
    }

    private fun hashPinWithPbkdf2(pin: String): String {
        val salt = ByteArray(16)
        SecureRandom().nextBytes(salt)
        val spec = PBEKeySpec(pin.toCharArray(), salt, 65536, 256)
        val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
        val digest = factory.generateSecret(spec).encoded
        val saltB64 = Base64.encodeToString(salt, Base64.NO_WRAP)
        val digestB64 = Base64.encodeToString(digest, Base64.NO_WRAP)
        return "PBKDF2_V1:$saltB64:$digestB64"
    }

    private fun verifyPinWithPbkdf2(pin: String, stored: String): Boolean {
        val parts = stored.split(":")
        if (parts.size != 3 || parts[0] != "PBKDF2_V1") return false
        val salt = Base64.decode(parts[1], Base64.NO_WRAP)
        val expected = Base64.decode(parts[2], Base64.NO_WRAP)
        val spec = PBEKeySpec(pin.toCharArray(), salt, 65536, 256)
        val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
        val actual = factory.generateSecret(spec).encoded
        return MessageDigest.isEqual(expected, actual)
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                notifChannelId,
                "Lembretes de Medicamentos e Saúde",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alertas locais 100% offline para medicamentos, medições e consultas."
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun postLocalNotification(id: Int, title: String, body: String): Boolean {
        return try {
            ensureNotificationChannel()
            val intent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK
            }
            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = PendingIntent.getActivity(this, id, intent, pendingFlags)

            val notification = NotificationCompat.Builder(this, notifChannelId)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()

            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(id, notification)
            true
        } catch (e: Exception) {
            false
        }
    }
}
