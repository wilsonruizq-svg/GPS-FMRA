package com.gpsfmra.gps_fmra

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.speech.tts.TextToSpeech
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import java.util.Locale
import java.util.concurrent.atomic.AtomicReference

/**
 * Dispara notificación + TTS en español cuando hay captura rápida sin editar.
 * Todo on-device (sin API remota).
 */
class DraftReminderReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent?) {
    if (intent?.action != ACTION_FIRE) return
    if (!DraftReminderScheduler.isEnabled(context)) return
    showNotification(context)
    speak(context, context.getString(R.string.draft_reminder_body))
    DraftReminderScheduler.rescheduleIfEnabled(context)
  }

  private fun showNotification(context: Context) {
    ensureChannel(context)
    val pending = QuickActionsIntents.pendingActivity(
      context,
      QuickActionsIntents.ACTION_EDIT_DRAFT,
      requestCode = 7711,
    )
    val notification = NotificationCompat.Builder(context, CHANNEL_ID)
      .setSmallIcon(R.mipmap.ic_launcher)
      .setContentTitle(context.getString(R.string.draft_reminder_title))
      .setContentText(context.getString(R.string.draft_reminder_body))
      .setPriority(NotificationCompat.PRIORITY_HIGH)
      .setCategory(NotificationCompat.CATEGORY_REMINDER)
      .setAutoCancel(true)
      .setContentIntent(pending)
      .setSound(android.provider.Settings.System.DEFAULT_NOTIFICATION_URI)
      .build()
    try {
      NotificationManagerCompat.from(context).notify(NOTIF_ID, notification)
    } catch (_: SecurityException) {
      // Sin permiso POST_NOTIFICATIONS en Android 13+.
    }
  }

  private fun ensureChannel(context: Context) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
    val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    val channel = NotificationChannel(
      CHANNEL_ID,
      context.getString(R.string.draft_reminder_channel),
      NotificationManager.IMPORTANCE_HIGH,
    ).apply {
      description = context.getString(R.string.draft_reminder_body)
      enableVibration(true)
      setSound(
        android.provider.Settings.System.DEFAULT_NOTIFICATION_URI,
        android.app.Notification.AUDIO_ATTRIBUTES_DEFAULT,
      )
    }
    mgr.createNotificationChannel(channel)
  }

  private fun speak(context: Context, text: String) {
    val holder = AtomicReference<TextToSpeech?>(null)
    val tts = TextToSpeech(context.applicationContext) { status ->
      val engine = holder.get() ?: return@TextToSpeech
      if (status != TextToSpeech.SUCCESS) {
        engine.shutdown()
        return@TextToSpeech
      }
      val es = Locale("es", "ES")
      val result = engine.setLanguage(es)
      if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
        engine.setLanguage(Locale.getDefault())
      }
      engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "gf77_draft")
      android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
        try {
          engine.stop()
          engine.shutdown()
        } catch (_: Exception) {
        }
      }, 8_000L)
    }
    holder.set(tts)
  }

  companion object {
    const val ACTION_FIRE = "com.gpsfmra.gps_fmra.DRAFT_REMINDER_FIRE"
    const val CHANNEL_ID = "draft_edit_reminders"
    const val NOTIF_ID = 77077
  }
}
