package com.gpsfmra.gps_fmra

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews

/** Widget de escritorio: botones SOS y Captura (etiquetas discretas). */
class QuickActionsWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
  ) {
    for (id in appWidgetIds) {
      appWidgetManager.updateAppWidget(id, buildViews(context))
    }
  }

  companion object {
    fun buildViews(context: Context): RemoteViews {
      val views = RemoteViews(context.packageName, R.layout.widget_quick_actions)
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
  }
}
