package io.getstream.agents.voice

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodChannel
import io.getstream.agents.voice.camera.CameraChannel

/** What voice calls need of Android beside the call's audio. */
class StreamAgentsVoicePlugin : FlutterPlugin, ActivityAware {
    private var camera: CameraChannel? = null
    private var callService: MethodChannel? = null
    private val onAppClosed: () -> Unit = { callService?.invokeMethod("appClosed", null) }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        camera = CameraChannel(context, binding.binaryMessenger, binding.textureRegistry)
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
        camera?.dispose()
        camera = null
        // Its calls went with the engine, and nobody is left to stop the service for them.
        VoiceCallService.stop(binding.applicationContext, onAppClosed)
        callService?.setMethodCallHandler(null)
        callService = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        camera?.attach(binding)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        camera?.detach(isChanging = false)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        camera?.detach(isChanging = true)
    }
}
