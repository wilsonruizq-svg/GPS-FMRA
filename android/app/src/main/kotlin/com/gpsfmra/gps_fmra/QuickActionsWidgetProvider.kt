package com.gpsfmra.gps_fmra

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import java.util.Calendar

/** Widget de escritorio 4x1: hora, día de la semana + «29 nov», iconos SOS y Captura. */
class QuickActionsWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
  ) {
    for (id in appWidgetIds) {
      appWidgetManager.updateAppWidget(id, buildViews(context))
    }
    scheduleMidnightRefresh(context)
  }

  override fun onReceive(context: Context, intent: Intent) {
    super.onReceive(context, intent)
    when (intent.action) {
      ACTION_REFRESH_DATE,
      Intent.ACTION_DATE_CHANGED,
      Intent.ACTION_TIME_CHANGED,
      Intent.ACTION_TIMEZONE_CHANGED,
      -> {
        refreshAll(context)
        scheduleMidnightRefresh(context)
      }
    }
  }

  override fun onDisabled(context: Context) {
    super.onDisabled(context)
    val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    alarm.cancel(midnightIntent(context))
  }

  companion object {
    private const val ACTION_REFRESH_DATE = "com.gpsfmra.gps_fmra.WIDGET_REFRESH_DATE"

    // Fijos en español: TextClock seguiría el idioma del teléfono y el CLDR
    // abrevia los meses con punto («nov.»).
    private val WEEKDAYS = arrayOf(
      "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado",
    )
    private val MONTHS = arrayOf(
      "ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic",
    )

    fun buildViews(context: Context): RemoteViews {
      val views = RemoteViews(context.packageName, R.layout.widget_quick_actions)
      val now = Calendar.getInstance()
      views.setTextViewText(
        R.id.widget_weekday,
        WEEKDAYS[now.get(Calendar.DAY_OF_WEEK) - Calendar.SUNDAY],
      )
      views.setTextViewText(
        R.id.widget_day_month,
        "${now.get(Calendar.DAY_OF_MONTH)} ${MONTHS[now.get(Calendar.MONTH)]}",
      )
      views.setOnClickPendingIntent(
        R.id.btn_sos,
        QuickActionsIntents.pendingActivity(
          context,
          QuickActionsIntents.ACTION_SOS,
          requestCode = 7701,
        ),
      )
      views.setOnClickPendingIntent(
        R.id.btn_capture,
        QuickActionsIntents.pendingActivity(
          context,
          QuickActionsIntents.ACTION_CAPTURE,
          requestCode = 7702,
        ),
      )
      return views
    }

    fun refreshAll(context: Context) {
      val mgr = AppWidgetManager.getInstance(context)
      val ids = mgr.getAppWidgetIds(ComponentName(context, QuickActionsWidgetProvider::class.java))
      for (id in ids) {
        mgr.updateAppWidget(id, buildViews(context))
      }
    }

    private fun midnightIntent(context: Context): PendingIntent {
      val intent = Intent(context, QuickActionsWidgetProvider::class.java).apply {
        action = ACTION_REFRESH_DATE
      }
      return PendingIntent.getBroadcast(
        context,
        7703,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
      )
    }

    /** Inexacta a propósito (sin SCHEDULE_EXACT_ALARM); updatePeriodMillis cubre retrasos. */
    private fun scheduleMidnightRefresh(context: Context) {
      val next = Calendar.getInstance().apply {
        add(Calendar.DAY_OF_YEAR, 1)
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 5)
        set(Calendar.MILLISECOND, 0)
      }
      val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
      val pending = midnightIntent(context)
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        alarm.setAndAllowWhileIdle(AlarmManager.RTC, next.timeInMillis, pending)
      } else {
        alarm.set(AlarmManager.RTC, next.timeInMillis, pending)
      }
    }
  }
}
