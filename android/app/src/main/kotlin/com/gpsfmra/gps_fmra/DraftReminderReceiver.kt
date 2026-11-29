package com.gpsfmra.gps_fmra

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.speech.tts.TextToSpeech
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
    DraftReminderNotifier.show(context)
    speak(context, context.getString(R.string.draft_reminder_body))
    DraftReminderScheduler.rescheduleIfEnabled(context)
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
  }
}
