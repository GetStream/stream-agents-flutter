package io.getstream.agents.voice.camera

import android.Manifest
import android.content.Context
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.view.Surface
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import io.flutter.view.TextureRegistry
import io.getstream.agents.voice.declares
import io.getstream.agents.voice.holds
import java.util.concurrent.ExecutionException
import java.util.concurrent.FutureTask

/**
 * The camera of a call, as the engine's Dart asks for it: one start at a time, each with its
 * `turn`. Everything here is the main thread's, except where it says so.
 */
internal class CameraChannel(
    private val context: Context,
    messenger: BinaryMessenger,
    private val registry: TextureRegistry,
) : MethodChannel.MethodCallHandler,
    PluginRegistry.RequestPermissionsResultListener,
    DisplayManager.DisplayListener,
    Camera2Vision.Listener {
    private val channel =
        MethodChannel(messenger, "io.getstream.agents.voice/camera").also {
            it.setMethodCallHandler(this)
        }
    private val main = Handler(Looper.getMainLooper())
    private val vision = Camera2Vision(context, this)
    private var activity: ActivityPluginBinding? = null

    /** The start the camera is on, or coming on, for. */
    private var turn: Int? = null

    /** The answer to it, until the camera is on. */
    private var starting: MethodChannel.Result? = null
    private var frames: KeptFrames? = null

    /** Goes on with the start, once the person has answered. */
    private var whenAnswered: (() -> Unit)? = null
    private var asks = 0

    /** What the preview draws, while the camera is on. */
    private var shown: Shown? = null

    /** The textures a camera may still draw into. */
    private val textures = mutableSetOf<PreviewTexture>()

    private class Shown(val spec: CameraSpec, val texture: PreviewTexture, var said: Map<String, Any>)

    fun attach(binding: ActivityPluginBinding) {
        activity = binding
        binding.addRequestPermissionsResultListener(this)
    }

    /** Lets go of the activity, which one made again after a change of configuration replaces. */
    fun detach(isChanging: Boolean) {
        activity?.removeRequestPermissionsResultListener(this)
        activity = null
        // The person's answer would have come to that activity.
        if (!isChanging && whenAnswered != null) stop()
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        stop()
        // Not left to the camera closing: by then the engine is gone, and releasing one throws.
        textures.toList().forEach { it.releaseNow() }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> start(call, result)
            "stop" -> {
                stop()
                result.success(null)
            }
            "jpeg" -> result.success(frames?.get(call.arguments as Int)?.jpeg)
            else -> result.notImplemented()
        }
    }

    private fun start(call: MethodCall, result: MethodChannel.Result) {
        val turn = call.argument<Int>("turn")!!
        val lens = if (call.argument<String>("facing") == "front") Lens.FRONT else Lens.BACK
        val kept = KeptFrames(call.argument<Int>("every")!!.toLong(), call.argument<Int>("keep")!!)
        // One that is changing lens is overtaken, not turned off.
        starting?.success(null)
        starting = result
        show(null)
        frames?.clear()
        frames = kept
        this.turn = turn
        val start =
            CameraStart(
                turn,
                lens,
                call.argument<Int>("longestSide")!!,
                call.argument<Int>("quality")!!,
                kept,
            )
        permitted { if (this.turn == turn) vision.start(start) }
    }

    /** Goes on with [then] once the app may use the camera, or refuses the start. */
    private fun permitted(then: () -> Unit) {
        if (context.holds(CAMERA)) {
            return then()
        }
        if (!context.declares(CAMERA)) return end("undeclared", null)
        val isAsked = whenAnswered != null
        whenAnswered = {
            if (context.holds(CAMERA)) then()
            else end("no-permission", null)
        }
        if (!isAsked) ask()
    }

    private fun ask() {
        val asking = activity?.activity ?: return end("no-permission", null)
        asks++
        asking.requestPermissions(arrayOf(CAMERA), REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST) return false
        val answered = whenAnswered ?: return true
        if (permissions.isEmpty()) {
            // Android asks one question at a time, and another one is on the screen.
            // For whichever start waits by then: a change of lens meanwhile takes this one's place.
            val asked = asks
            main.postDelayed(
                { if (whenAnswered != null && asks == asked) ask() },
                ASK_AGAIN_AFTER_MS,
            )
            return true
        }
        whenAnswered = null
        answered()
        return true
    }

    private fun stop() {
        if (turn == null) return
        turn = null
        whenAnswered = null
        frames?.clear()
        frames = null
        show(null)
        vision.stop()
        starting?.success(null)
        starting = null
    }

    /** The camera went off by itself, or could not be turned on. */
    private fun end(reason: String, message: String?) {
        val ended = turn ?: return
        val waiting = starting
        starting = null
        stop()
        if (waiting != null) {
            waiting.error(reason, message, null)
        } else {
            channel.invokeMethod("ended", mapOf("turn" to ended, "reason" to reason))
        }
    }

    private fun show(next: Shown?) {
        val displays = context.getSystemService(DisplayManager::class.java)
        if (shown == null && next != null) displays?.registerDisplayListener(this, main)
        if (shown != null && next == null) displays?.unregisterDisplayListener(this)
        shown = next
    }

    override fun onDisplayChanged(displayId: Int) {
        val shown = shown ?: return
        val now = shown.texture.said(shown.spec)
        if (now == shown.said) return
        shown.said = now
        channel.invokeMethod("preview", now + ("turn" to turn))
    }

    override fun onDisplayAdded(displayId: Int) = Unit

    override fun onDisplayRemoved(displayId: Int) = Unit

    // The camera's own threads.

    override fun onState(
        turn: Int,
        state: CameraState,
        spec: CameraSpec?,
        preview: PreviewSurface?,
    ) {
        main.post {
            if (turn != this.turn) return@post
            when (state) {
                is CameraState.On -> {
                    val texture = preview as PreviewTexture
                    val said = texture.said(checkNotNull(spec))
                    show(Shown(spec, texture, said))
                    starting?.success(said + ("facing" to state.lens.name.lowercase()))
                    starting = null
                }
                is CameraState.Failed ->
                    end(state.reason.name.lowercase().replace('_', '-'), "the camera failed")
                CameraState.Off,
                CameraState.Opening -> Unit
            }
        }
    }

    override fun onFrame(turn: Int, frame: KeptFrames.Frame) {
        main.post {
            if (turn != this.turn) return@post
            channel.invokeMethod(
                "picture",
                mapOf("turn" to turn, "id" to frame.id, "at" to frame.capturedAt),
            )
        }
    }

    /** Waits for the main thread, which never waits for the camera's. */
    override fun openPreview(spec: CameraSpec): PreviewSurface? {
        val made = FutureTask { PreviewTexture(registry.createSurfaceProducer(), spec.previewSize) }
        main.post(made)
        return try {
            made.get()
        } catch (e: ExecutionException) {
            null
        }
    }

    /** A Flutter texture the camera draws into. */
    private inner class PreviewTexture(
        private val producer: TextureRegistry.SurfaceProducer,
        size: Size,
    ) : PreviewSurface {
        override val surface: Surface

        init {
            producer.setSize(size.width, size.height)
            surface = producer.surface
            textures += this
        }

        override fun release() {
            main.post(::releaseNow)
        }

        fun releaseNow() {
            if (textures.remove(this)) producer.release()
        }

        /** How Dart draws it upright. */
        fun said(spec: CameraSpec): Map<String, Any> {
            val display = Camera2Vision.displayRotation(context)
            val size = spec.previewSize
            // A producer that applies the camera's own transform has it upright, and a front lens
            // mirrored, for a display that is not turned.
            val isTransformed = producer.handlesCropAndRotation()
            val isSideways = isTransformed && spec.sensorOrientation % 180 != 0
            val degrees =
                if (isTransformed) (360 - display) % 360
                else Upright.degrees(spec.sensorOrientation, display, spec.lens)
            return mapOf(
                "texture" to producer.id().toInt(),
                "width" to if (isSideways) size.height else size.width,
                "height" to if (isSideways) size.width else size.height,
                "turns" to degrees / 90,
                "mirrored" to (spec.lens == Lens.FRONT && !isTransformed),
            )
        }
    }

    private companion object {
        const val CAMERA = Manifest.permission.CAMERA
        const val REQUEST = 0x5A6E
        const val ASK_AGAIN_AFTER_MS = 500L
    }
}
