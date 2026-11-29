package com.gpsfmra.gps_fmra

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock

/** Agenda recordatorios on-device (AlarmManager) para borradores por editar. */
object DraftReminderScheduler {
  private const val PREFS = "gf77_draft_reminder"
  private const val KEY_ENABLED = "enabled"
  private const val REQ = 7710

  /**
   * Primera alerta de refuerzo ~15 min (ya hay notificación inmediata al capturar).
   * Luego cada 2 h mientras queden borradores.
   */
  const val FIRST_DELAY_MS = 15L * 60L * 1000L
  const val REPEAT_DELAY_MS = 2L * 60L * 60L * 1000L

  fun schedule(context: Context, delayMs: Long = FIRST_DELAY_MS) {
    val app = context.applicationContext
    app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      .edit()
      .putBoolean(KEY_ENABLED, true)
      .apply()

    val am = app.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    val pi = pending(app)
    val triggerAt = SystemClock.elapsedRealtime() + delayMs.coerceAtLeast(5_000L)
    try {
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        am.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
      } else {
        @Suppress("DEPRECATION")
        am.setExact(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
      }
    } catch (_: SecurityException) {
      am.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
    }
  }

  fun cancel(context: Context) {
    val app = context.applicationContext
    app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      .edit()
      .putBoolean(KEY_ENABLED, false)
      .apply()
    val am = app.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    am.cancel(pending(app))
  }

  fun isEnabled(context: Context): Boolean {
    return context.applicationContext
      .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      .getBoolean(KEY_ENABLED, false)
  }

  fun rescheduleIfEnabled(context: Context) {
    if (isEnabled(context)) {
      schedule(context, REPEAT_DELAY_MS)
    }
  }

  private fun pending(context: Context): PendingIntent {
    val intent = Intent(context, DraftReminderReceiver::class.java).apply {
      action = DraftReminderReceiver.ACTION_FIRE
    }
    return PendingIntent.getBroadcast(
      context,
      REQ,
      intent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
  }
}
