package io.getstream.agents.voice

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

/** What voice calls need of Android beside WebRTC. */
class StreamAgentsVoicePlugin : FlutterPlugin {
    private var callService: MethodChannel? = null
    private val onAppClosed: () -> Unit = { callService?.invokeMethod("appClosed", null) }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        callService =
            MethodChannel(binding.binaryMessenger, "io.getstream.agents.voice/call_service").also {
                it.setMethodCallHandler { call, result ->
                    when (call.method) {
                        "start" -> VoiceCallService.start(context, onAppClosed)
                        "stop" -> VoiceCallService.stop(context, onAppClosed)
                        else -> return@setMethodCallHandler result.notImplemented()
                    }
                    result.success(null)
                }
            }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // Its calls went with the engine, and nobody is left to stop the service for them.
        VoiceCallService.stop(binding.applicationContext, onAppClosed)
        callService?.setMethodCallHandler(null)
        callService = null
    }
}
