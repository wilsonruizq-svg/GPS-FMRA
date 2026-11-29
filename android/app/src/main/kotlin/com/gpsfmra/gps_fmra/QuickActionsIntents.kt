package com.gpsfmra.gps_fmra

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri

object QuickActionsIntents {
  const val EXTRA_QUICK_ACTION = "quick_action"
  const val ACTION_SOS = "sos"
  const val ACTION_CAPTURE = "capture"
  const val ACTION_EDIT_DRAFT = "edit_draft"

  fun parseAction(intent: Intent?): String? {
    if (intent == null) return null
    val extra = intent.getStringExtra(EXTRA_QUICK_ACTION)?.trim()?.lowercase()
    if (!extra.isNullOrEmpty()) return normalize(extra)
    val data = intent.data ?: return null
    if (data.scheme != "gpsfmra") return null
    if (data.host == "quick") {
      val path = data.path?.trim('/')?.lowercase().orEmpty()
      return normalize(path.ifEmpty { data.lastPathSegment })
    }
    return null
  }

  fun normalize(raw: String?): String? {
    return when (raw?.trim()?.lowercase()) {
      ACTION_SOS, "emergency" -> ACTION_SOS
      ACTION_CAPTURE, "captura", "guardar", "place" -> ACTION_CAPTURE
      ACTION_EDIT_DRAFT, "edit", "draft" -> ACTION_EDIT_DRAFT
      else -> null
    }
  }

  fun launchIntent(context: Context, action: String): Intent {
    return Intent(context, MainActivity::class.java).apply {
      this.action = Intent.ACTION_VIEW
      data = Uri.parse("gpsfmra://quick/$action")
      putExtra(EXTRA_QUICK_ACTION, action)
      addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
    }
  }

  fun pendingActivity(
    context: Context,
    action: String,
    requestCode: Int,
  ): PendingIntent {
    return PendingIntent.getActivity(
      context,
      requestCode,
      launchIntent(context, action),
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
  }
}
