package io.getstream.agents.voice.camera

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.ImageFormat
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.CaptureResult
import android.hardware.camera2.TotalCaptureResult
import android.hardware.display.DisplayManager
import android.media.ImageReader
import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import android.view.Display
import android.view.Surface
import io.getstream.agents.voice.camera.CameraMachine.Command
import io.getstream.agents.voice.camera.CameraMachine.Event
import io.getstream.agents.voice.holds
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/** What the camera is turned on for, and how it is sampled. */
internal class CameraStart(
    /** Told back with everything the camera does for this start. */
    val turn: Int,
    val lens: Lens,
    /** The longest side a frame is kept at, in pixels. */
    val longestSide: Int,
    /** The JPEG quality a frame is kept at, from 0 to 100. */
    val quality: Int,
    val frames: KeptFrames,
)

/** What a preview is drawn into. */
internal interface PreviewSurface {
    val surface: Surface

    fun release()
}

/**
 * This device's camera through Camera2, sampled into [KeptFrames] for the agent.
 *
 * The capture session has two outputs, a pair every camera supports: a YUV reader the camera
 * streams into, and the preview. A still every half second would make the preview hitch, so each
 * frame the reader gets is taken if [KeptFrames.due] says one is due and none is being encoded. It
 * is copied out, then encoded off the camera's thread.
 *
 * Every Camera2 callback and [CameraMachine] run on one `HandlerThread`, made when the camera is
 * started and ended once it has closed. A failure is told once and the camera closed; nothing is
 * tried again.
 */
internal class Camera2Vision(context: Context, private val listener: Listener) {
    /** What the camera does, told on its own threads. */
    interface Listener {
        /** Makes what the preview of [spec] is drawn into, or null when it could not. */
        fun openPreview(spec: CameraSpec): PreviewSurface?

        fun onState(turn: Int, state: CameraState, spec: CameraSpec?, preview: PreviewSurface?)

        fun onFrame(turn: Int, frame: KeptFrames.Frame)
    }

    private val context = context.applicationContext

    /** Guards the thread, and the count of calls posted to it but not yet run. */
    private val lock = Any()
    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var posted = 0

    /** One encode at a time, off the camera's thread. */
    private val encoder: ExecutorService = Executors.newSingleThreadExecutor()

    // Everything below is the camera thread's.
    private val machine = CameraMachine()
    private val queue = ArrayDeque<Event>()
    private var dispatching = false
    private var state: CameraState = CameraState.Off
    private var start: CameraStart? = null

    /** What was told last, and for which start: turns count from 1 again after a hot restart. */
    private var told: Pair<CameraStart, CameraState>? = null

    /** The cameras found, by id, as they were last looked up. */
    private val specs = mutableMapOf<String, CameraSpec>()

    /** The camera opening or open. */
    private var spec: CameraSpec? = null
    private var device: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var stream: ImageReader? = null
    private var preview: PreviewSurface? = null
    private val encoding = AtomicBoolean(false)
    private var exposing = 0
    private var exposed = false

    /** Turns the camera on, or changes to another lens. Any thread. */
    fun start(how: CameraStart) = post {
        start = how
        when (val found = find(how)) {
            is Found.Camera -> {
                specs[found.spec.id] = found.spec
                dispatch(Event.Start(found.spec.id, found.spec.lens))
                // On already, on the only lens there is.
                if (state is CameraState.On) tell(state)
            }
            is Found.Refused -> {
                dispatch(
                    if (machine.active) Event.Stop else Event.OpenRefused(found.failure)
                )
                // The machine reports a change only, and it may have failed like this before.
                tell(CameraState.Failed(found.failure))
            }
        }
    }

    /** Turns the camera off, unless it is off. Any thread; never waits for it to close. */
    fun stop() {
        synchronized(lock) { if (handler == null) return }
        post { dispatch(Event.Stop) }
    }

    /** Runs [block] on the camera's thread, starting one if none is running. */
    private fun post(block: () -> Unit) {
        val target =
            synchronized(lock) {
                posted++
                handler
                    ?: HandlerThread(THREAD).let {
                        it.start()
                        thread = it
                        Handler(it.looper).also { made -> handler = made }
                    }
            }
        target.post {
            synchronized(lock) { posted-- }
            block()
            endIfIdle()
        }
    }

    /** Ends the camera's thread once nothing is open and no call is waiting to run on it. */
    private fun endIfIdle() {
        if (!machine.idle || device != null) return
        synchronized(lock) {
            if (posted > 0) return
            thread?.quitSafely()
            thread = null
            handler = null
        }
    }

    private sealed interface Found {
        class Camera(val spec: CameraSpec) : Found

        class Refused(val failure: CameraFailure) : Found
    }

    /** The camera to open, or why there is none to have. */
    private fun find(how: CameraStart): Found {
        if (!context.holds(Manifest.permission.CAMERA)) {
            return Found.Refused(CameraFailure.NO_PERMISSION)
        }
        val manager = manager() ?: return Found.Refused(CameraFailure.NO_CAMERA)
        val cameras =
            try {
                manager.cameraIdList.mapNotNull { info(manager, it) }
            } catch (e: CameraAccessException) {
                return Found.Refused(refusal(e))
            } catch (e: SecurityException) {
                return Found.Refused(CameraFailure.NO_PERMISSION)
            } catch (e: RuntimeException) {
                return Found.Refused(CameraFailure.ERROR)
            }
        val chosen =
            CameraChooser.choose(cameras, how.lens, how.longestSide)
                ?: return Found.Refused(CameraFailure.NO_CAMERA)
        return Found.Camera(chosen)
    }

    private fun manager(): CameraManager? = context.getSystemService(CameraManager::class.java)

    private fun info(manager: CameraManager, id: String): CameraInfo? {
        val characteristics = manager.getCameraCharacteristics(id)
        val lens =
            when (characteristics.get(CameraCharacteristics.LENS_FACING)) {
                CameraCharacteristics.LENS_FACING_BACK -> Lens.BACK
                CameraCharacteristics.LENS_FACING_FRONT -> Lens.FRONT
                else -> return null
            }
        val map =
            characteristics.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
                ?: return null
        fun sizes(of: Array<android.util.Size>?) = of.orEmpty().map { Size(it.width, it.height) }
        return CameraInfo(
            id = id,
            lens = lens,
            sensorOrientation = characteristics.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 0,
            frameSizes = sizes(map.getOutputSizes(ImageFormat.YUV_420_888)),
            previewSizes = sizes(map.getOutputSizes(SurfaceTexture::class.java)),
        )
    }

    /** Feeds [event] to the machine and carries out what it says, including what that leads to. */
    private fun dispatch(event: Event) {
        queue.addLast(event)
        if (dispatching) return
        dispatching = true
        try {
            while (queue.isNotEmpty()) machine.on(queue.removeFirst()).forEach(::run)
        } finally {
            dispatching = false
        }
    }

    private fun run(command: Command) {
        when (command) {
            is Command.Open -> open(command.id)
            Command.Configure -> configure()
            Command.StartRepeating -> startRepeating()
            Command.Close -> close()
            is Command.Report -> {
                state = command.state
                (state as? CameraState.Failed)?.let { Log.w(TAG, "Camera failed: ${it.reason}") }
                tell(state)
            }
        }
    }

    /** Tells the start [state], once. */
    private fun tell(state: CameraState) {
        val start = start ?: return
        if (told == start to state) return
        told = start to state
        listener.onState(start.turn, state, spec, preview)
    }

    @SuppressLint(
        "MissingPermission"
    ) // find() checked CAMERA before Start, and a refusal is mapped.
    private fun open(id: String) {
        spec = specs[id]
        val manager = manager() ?: return dispatch(Event.OpenRefused(CameraFailure.NO_CAMERA))
        try {
            manager.openCamera(id, deviceCallback, handler)
        } catch (e: CameraAccessException) {
            dispatch(Event.OpenRefused(refusal(e)))
        } catch (e: SecurityException) {
            dispatch(Event.OpenRefused(CameraFailure.NO_PERMISSION))
        } catch (e: IllegalArgumentException) {
            // The camera went away between being found and opened.
            dispatch(Event.OpenRefused(CameraFailure.NO_CAMERA))
        }
    }

    private val deviceCallback =
        object : CameraDevice.StateCallback() {
            override fun onOpened(camera: CameraDevice) {
                device = camera
                dispatch(Event.Opened)
            }

            override fun onDisconnected(camera: CameraDevice) {
                device = camera
                dispatch(Event.Disconnected)
            }

            override fun onError(camera: CameraDevice, error: Int) {
                device = camera
                dispatch(Event.Error(error))
            }

            override fun onClosed(camera: CameraDevice) {
                if (camera !== device) return
                release()
                dispatch(Event.Closed)
                endIfIdle()
            }
        }

    /** Makes the session, of the stream reader and the preview. */
    private fun configure() {
        val opened = device ?: return dispatch(Event.ConfigureFailed)
        val chosen = spec ?: return dispatch(Event.ConfigureFailed)
        try {
            val shown =
                listener.openPreview(chosen)?.also { preview = it }
                    ?: return dispatch(Event.ConfigureFailed)
            val streamTo = streamReader(chosen).also { stream = it }
            @Suppress("DEPRECATION") // SessionConfiguration is API 28; this runs from 24.
            opened.createCaptureSession(
                listOf(shown.surface, streamTo.surface),
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(made: CameraCaptureSession) {
                        if (device !== opened) return made.close()
                        session = made
                        dispatch(Event.Configured)
                    }

                    override fun onConfigureFailed(made: CameraCaptureSession) {
                        if (device === opened) dispatch(Event.ConfigureFailed)
                    }
                },
                handler,
            )
        } catch (e: CameraAccessException) {
            dispatch(Event.ConfigureFailed)
        } catch (e: RuntimeException) {
            // IllegalStateException for a device already closed, IllegalArgumentException for a
            // surface it cannot draw to, or a reader that could not be made.
            dispatch(Event.ConfigureFailed)
        }
    }

    private fun streamReader(spec: CameraSpec): ImageReader =
        ImageReader.newInstance(
                spec.frameSize.width,
                spec.frameSize.height,
                ImageFormat.YUV_420_888,
                2,
            )
            .apply { setOnImageAvailableListener(::onStreamed, handler) }

    /** Keeps the camera streaming into the reader and the preview. */
    private fun startRepeating() {
        val made = session ?: return dispatch(Event.ConfigureFailed)
        val streamTo = stream ?: return dispatch(Event.ConfigureFailed)
        val shown = preview ?: return dispatch(Event.ConfigureFailed)
        try {
            val request =
                made.device.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
                    addTarget(streamTo.surface)
                    addTarget(shown.surface)
                    set(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
                }
            made.setRepeatingRequest(request.build(), exposure, handler)
        } catch (e: CameraAccessException) {
            return dispatch(Event.ConfigureFailed)
        } catch (e: RuntimeException) {
            return dispatch(Event.ConfigureFailed)
        }
    }

    /** Notes once the camera's exposure has settled, so frames taken before it are not too dark. */
    private val exposure =
        object : CameraCaptureSession.CaptureCallback() {
            override fun onCaptureCompleted(
                session: CameraCaptureSession,
                request: CaptureRequest,
                result: TotalCaptureResult,
            ) {
                if (exposed) return
                exposing++
                exposed =
                    when (result.get(CaptureResult.CONTROL_AE_STATE)) {
                        null,
                        CaptureResult.CONTROL_AE_STATE_CONVERGED,
                        CaptureResult.CONTROL_AE_STATE_FLASH_REQUIRED,
                        CaptureResult.CONTROL_AE_STATE_LOCKED -> true
                        else -> exposing >= SETTLE_AT_MOST
                    }
            }
        }

    /** Takes the frame the stream just gave if one is due and none is being encoded. */
    private fun onStreamed(reader: ImageReader) {
        val image =
            try {
                reader.acquireLatestImage()
            } catch (e: IllegalStateException) {
                null
            } ?: return
        try {
            // Without a session it is a last frame of a camera that is closing.
            if (session == null || !exposed || encoding.get()) return
            val how = start ?: return
            val chosen = spec ?: return
            val due = how.frames.due() ?: return
            val turn =
                Upright.degrees(chosen.sensorOrientation, displayRotation(context), chosen.lens)
            val picture =
                try {
                    JpegFrames.upright(image, turn, how.longestSide)
                } catch (e: RuntimeException) {
                    null
                } ?: return
            encoding.set(true)
            encoder.execute {
                try {
                    picture
                        .jpeg(how.quality)
                        ?.let { how.frames.keep(due, it) }
                        ?.let { listener.onFrame(how.turn, it) }
                } finally {
                    encoding.set(false)
                }
            }
        } finally {
            image.close()
        }
    }

    /** Closes the session and the camera; [release] follows once it has closed. */
    private fun close() {
        val running = session
        session = null
        try {
            running?.close()
        } catch (e: RuntimeException) {
            // Already closed with its camera.
        }
        val open = device
        if (open == null) {
            // Nothing was opened, so no close will be called back: it is closed now.
            release()
            dispatch(Event.Closed)
            return
        }
        try {
            open.close()
        } catch (e: RuntimeException) {
            // Closing twice is allowed; anything else leaves the camera to the system.
        }
    }

    /** Lets go of everything the open camera used, once it has closed. */
    private fun release() {
        exposing = 0
        exposed = false
        device = null
        session = null
        stream?.close()
        stream = null
        preview?.release()
        preview = null
    }

    private fun refusal(e: CameraAccessException): CameraFailure =
        when (e.reason) {
            CameraAccessException.CAMERA_IN_USE,
            CameraAccessException.MAX_CAMERAS_IN_USE -> CameraFailure.IN_USE
            CameraAccessException.CAMERA_DISABLED -> CameraFailure.DISABLED
            CameraAccessException.CAMERA_DISCONNECTED -> CameraFailure.DISCONNECTED
            else -> CameraFailure.ERROR
        }

    companion object {
        private const val TAG = "StreamAgents"
        private const val THREAD = "stream-agents-camera"

        /** How many frames wait for the exposure to settle, for a camera that never says it has. */
        private const val SETTLE_AT_MOST = 30

        /** The degrees the display is turned from its natural orientation. */
        fun displayRotation(context: Context): Int =
            when (
                context
                    .getSystemService(DisplayManager::class.java)
                    ?.getDisplay(Display.DEFAULT_DISPLAY)
                    ?.rotation
            ) {
                Surface.ROTATION_90 -> 90
                Surface.ROTATION_180 -> 180
                Surface.ROTATION_270 -> 270
                else -> 0
            }
    }
}
