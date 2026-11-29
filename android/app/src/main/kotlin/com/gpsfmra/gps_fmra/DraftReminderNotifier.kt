package com.gpsfmra.gps_fmra

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/** Notificaciones on-device de captura / recordatorio de edición. */
object DraftReminderNotifier {
  const val CHANNEL_ID = "draft_edit_reminders"
  const val NOTIF_ID = 77077

  fun ensureChannel(context: Context) {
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

  fun show(
    context: Context,
    title: String? = null,
    body: String? = null,
  ) {
    ensureChannel(context)
    val pending = QuickActionsIntents.pendingActivity(
      context,
      QuickActionsIntents.ACTION_EDIT_DRAFT,
      requestCode = 7711,
    )
    val notification = NotificationCompat.Builder(context, CHANNEL_ID)
      .setSmallIcon(R.mipmap.ic_launcher)
      .setContentTitle(title ?: context.getString(R.string.draft_reminder_title))
      .setContentText(body ?: context.getString(R.string.draft_reminder_body))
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

  fun cancel(context: Context) {
    NotificationManagerCompat.from(context).cancel(NOTIF_ID)
  }
}
