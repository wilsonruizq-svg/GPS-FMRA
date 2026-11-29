package com.gpsfmra.gps_fmra

import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.view.WindowManager
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.atomic.AtomicReference

// FlutterFragmentActivity requerido por local_auth (huella / biometría).
class MainActivity : FlutterFragmentActivity() {
  private var pendingQuickAction: String? = null
  private var quickChannel: MethodChannel? = null

  override fun onCreate(savedInstanceState: Bundle?) {
    // Evita immersive/edge-to-edge pelear con el IME al editar texto (Realme).
    WindowCompat.setDecorFitsSystemWindows(window, true)
    super.onCreate(savedInstanceState)
    consumeQuickAction(intent)
  }

  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    consumeQuickAction(intent)
    emitPendingQuickAction()
  }

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      KEEP_ALIVE_CHANNEL,
    ).setMethodCallHandler { call, result ->
      when (call.method) {
        "startKeepAlive" -> {
          KeepAliveService.start(applicationContext, launchApp = false)
          result.success(true)
        }
        "stopKeepAlive" -> {
          KeepAliveService.stop(applicationContext)
          result.success(true)
        }
        else -> result.notImplemented()
      }
    }

    quickChannel = MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      QUICK_CHANNEL,
    ).also { channel ->
      channel.setMethodCallHandler { call, result ->
        when (call.method) {
          "getPendingQuickAction" -> {
            val action = pendingQuickAction
            pendingQuickAction = null
            result.success(action)
          }
          "scheduleDraftReminder" -> {
            val delayMs = (call.argument<Number>("delayMs")?.toLong())
              ?: DraftReminderScheduler.FIRST_DELAY_MS
            DraftReminderScheduler.schedule(applicationContext, delayMs)
            result.success(true)
          }
          "cancelDraftReminder" -> {
            DraftReminderScheduler.cancel(applicationContext)
            result.success(true)
          }
          "isDraftReminderScheduled" -> {
            result.success(DraftReminderScheduler.isEnabled(applicationContext))
          }
          "speakDraftReminder" -> {
            val text = call.argument<String>("text")
              ?: getString(R.string.draft_reminder_body)
            speakNow(text)
            result.success(true)
          }
          "showDraftSavedNotification" -> {
            val title = call.argument<String>("title")
              ?: getString(R.string.draft_saved_title)
            val body = call.argument<String>("body")
              ?: getString(R.string.draft_saved_body)
            DraftReminderNotifier.show(applicationContext, title, body)
            result.success(true)
          }
          "cancelDraftNotification" -> {
            DraftReminderNotifier.cancel(applicationContext)
            result.success(true)
          }
          "moveTaskToBack" -> {
            moveTaskToBack(true)
            result.success(true)
          }
          // GF-77: durante edición de captura usar adjustPan (Realme IME).
          "setSoftInputMode" -> {
            val mode = call.argument<String>("mode") ?: "resize"
            val flags = when (mode) {
              "pan" -> WindowManager.LayoutParams.SOFT_INPUT_ADJUST_PAN
              else -> WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
            }
            window.setSoftInputMode(flags)
            WindowCompat.setDecorFitsSystemWindows(window, true)
            result.success(true)
          }
          else -> result.notImplemented()
        }
      }
    }
    emitPendingQuickAction()
  }

  private fun consumeQuickAction(intent: Intent?) {
    val action = QuickActionsIntents.parseAction(intent) ?: return
    pendingQuickAction = action
  }

  private fun emitPendingQuickAction() {
    val action = pendingQuickAction ?: return
    quickChannel?.invokeMethod("onQuickAction", action)
  }

  private fun speakNow(text: String) {
    val holder = AtomicReference<TextToSpeech?>(null)
    val tts = TextToSpeech(applicationContext) { status ->
      val engine = holder.get() ?: return@TextToSpeech
      if (status != TextToSpeech.SUCCESS) {
        engine.shutdown()
        return@TextToSpeech
      }
      val es = Locale("es", "ES")
      val lang = engine.setLanguage(es)
      if (lang == TextToSpeech.LANG_MISSING_DATA || lang == TextToSpeech.LANG_NOT_SUPPORTED) {
        engine.language = Locale.getDefault()
      }
      engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "gf77_now")
      Handler(Looper.getMainLooper()).postDelayed({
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
    private const val KEEP_ALIVE_CHANNEL = "gps_fmra/keep_alive"
    private const val QUICK_CHANNEL = "gps_fmra/quick_actions"
  }
}
