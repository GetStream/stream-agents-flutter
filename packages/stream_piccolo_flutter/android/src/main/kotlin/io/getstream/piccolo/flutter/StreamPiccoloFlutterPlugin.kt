package io.getstream.piccolo.flutter

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/** PiccoloRTC calls for Flutter: the channels, the calls behind them and what ends them. */
class StreamPiccoloFlutterPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler,
    PluginRegistry.RequestPermissionsResultListener {
    private val main = Handler(Looper.getMainLooper())
    private val calls = HashMap<Int, CallBridge>()

    private var context: Context? = null
    private var methods: MethodChannel? = null
    private var events: EventChannel? = null
    private var levels: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private var levelSink: EventChannel.EventSink? = null
    private var activity: ActivityPluginBinding? = null
    private var microphoneAnswer: MethodChannel.Result? = null

    private val sendLevels = object : Runnable {
        override fun run() {
            val sink = levelSink ?: return
            calls.values.forEach { sink.success(it.levels()) }
            main.postDelayed(this, LEVELS_INTERVAL_MS)
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        methods = MethodChannel(binding.binaryMessenger, "$CHANNELS/methods").also {
            it.setMethodCallHandler(this)
        }
        events = EventChannel(binding.binaryMessenger, "$CHANNELS/events").also {
            it.setStreamHandler(
                object : EventChannel.StreamHandler {
                    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
                        eventSink = sink
                    }

                    override fun onCancel(arguments: Any?) {
                        eventSink = null
                    }
                },
            )
        }
        levels = EventChannel(binding.binaryMessenger, "$CHANNELS/levels").also {
            it.setStreamHandler(
                object : EventChannel.StreamHandler {
                    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
                        levelSink = sink
                        main.removeCallbacks(sendLevels)
                        main.post(sendLevels)
                    }

                    override fun onCancel(arguments: Any?) {
                        levelSink = null
                        main.removeCallbacks(sendLevels)
                    }
                },
            )
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // Its calls went with the engine, and nobody is left to leave them.
        closeCalls()
        main.removeCallbacks(sendLevels)
        methods?.setMethodCallHandler(null)
        events?.setStreamHandler(null)
        levels?.setStreamHandler(null)
        methods = null
        events = null
        levels = null
        eventSink = null
        levelSink = null
        context = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // What Dart says first, so that a hot restart does not leave a live call behind.
            "reset" -> {
                closeCalls()
                result.success(null)
            }
            "requestMicrophonePermission" -> requestMicrophone(result)
            "create" -> create(call, result)
            else -> {
                val callId = call.argument<Int>("callId")
                val bridge = calls[callId]
                    ?: return result.error("closed", "There is no call $callId.", null)
                when (call.method) {
                    "join" -> bridge.join(result)
                    "leave" -> bridge.leave(result) { calls.remove(callId, bridge) }
                    else -> try {
                        bridge.handle(call, result)
                    } catch (error: Exception) {
                        result.error("failed", error.message, null)
                    }
                }
            }
        }
    }

    private fun create(call: MethodCall, result: MethodChannel.Result) {
        val callId = call.argument<Int>("callId")!!
        val bridge = try {
            CallBridge(
                callId = callId,
                config = call.argument<Map<*, *>>("config")!!,
                context = context!!,
                emit = { message -> eventSink?.success(message) },
                requestToken = ::requestToken,
            )
        } catch (error: Throwable) {
            return result.error("invalid_argument", error.message, null)
        }
        calls[callId] = bridge
        result.success(bridge.state())
    }

    private fun requestToken(callId: Int, answer: (String?) -> Unit) {
        val channel = methods ?: return answer(null)
        channel.invokeMethod(
            "requestToken",
            mapOf("callId" to callId, "reason" to null),
            object : MethodChannel.Result {
                override fun success(token: Any?) = answer(token as? String)

                override fun error(code: String, message: String?, details: Any?) = answer(null)

                override fun notImplemented() = answer(null)
            },
        )
    }

    private fun closeCalls() {
        calls.values.forEach { it.dispose() }
        calls.clear()
    }

    private fun requestMicrophone(result: MethodChannel.Result) {
        val granted = context?.checkSelfPermission(Manifest.permission.RECORD_AUDIO)
        if (granted == PackageManager.PERMISSION_GRANTED) return result.success(true)
        val activity = activity?.activity
            ?: return result.error("no_activity", "Asking for the microphone needs an activity.", null)
        microphoneAnswer?.success(false)
        microphoneAnswer = result
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), MICROPHONE_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != MICROPHONE_REQUEST) return false
        microphoneAnswer?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        microphoneAnswer = null
        return true
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        activity?.removeRequestPermissionsResultListener(this)
        activity = null
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    private companion object {
        const val CHANNELS = "io.getstream.piccolo.flutter"
        const val LEVELS_INTERVAL_MS = 33L
        const val MICROPHONE_REQUEST = 0x71cc
    }
}
