package io.getstream.agents.voice.camera

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/** Which way a camera faces. A camera on a cable faces neither and is not used. */
internal enum class Lens {
    BACK,
    FRONT,
}

/** A picture's size in pixels, as a camera lists it: landscape, width first. */
internal data class Size(val width: Int, val height: Int) {
    val longest: Int
        get() = max(width, height)

    val shortest: Int
        get() = min(width, height)

    val area: Long
        get() = width.toLong() * height

    /** The longest side over the shortest, so a size and its portrait twin compare equal. */
    val ratio: Double
        get() = if (shortest == 0) 0.0 else longest.toDouble() / shortest
}

/** What a camera says about itself, read from its `CameraCharacteristics`. */
internal data class CameraInfo(
    val id: String,
    val lens: Lens,
    val sensorOrientation: Int,
    /** Sizes it writes `ImageFormat.YUV_420_888` at. */
    val frameSizes: List<Size>,
    /** Sizes it draws a preview at. */
    val previewSizes: List<Size>,
)

/** The camera chosen, and the size of each picture it is asked for. */
internal data class CameraSpec(
    val id: String,
    val lens: Lens,
    val sensorOrientation: Int,
    val frameSize: Size,
    val previewSize: Size,
)

/** Which camera the agent looks through, and at what sizes. */
internal object CameraChooser {
    /** The widest either is asked for: what a phone shows a preview at, and cheap to draw. */
    private val AT_MOST = Size(1280, 720)

    /** The least a preview of another shape is asked for, on its short side. */
    private const val PREVIEW_AT_LEAST = 320

    private const val WIDE = 16.0 / 9.0
    private const val SAME_SHAPE = 0.02

    /**
     * The first camera facing [lens] that can do both pictures, else the first such one facing the
     * other way, else null: this device has no camera to look through.
     * - The frames the agent is shown come from a YUV stream within 1280×720, which every camera
     *   streams beside a preview: the smallest 16:9 size at least [longest] long, scaled down
     *   after, else the largest 16:9 size, else the largest of any shape, else the smallest there
     *   is.
     * - The preview is the largest size of the frames' shape within 1280×720, so what the person
     *   sees is what the agent sees, else the smallest at least 320 on its short side.
     */
    fun choose(cameras: List<CameraInfo>, lens: Lens, longest: Int): CameraSpec? {
        val usable =
            cameras.filter {
                it.frameSizes.isNotEmpty() && it.previewSizes.isNotEmpty()
            }
        val camera = usable.firstOrNull { it.lens == lens } ?: usable.firstOrNull() ?: return null
        val frames = frameSize(camera.frameSizes, longest)
        return CameraSpec(
            id = camera.id,
            lens = camera.lens,
            sensorOrientation = camera.sensorOrientation,
            frameSize = frames,
            previewSize = previewSize(camera.previewSizes, frames),
        )
    }

    private fun frameSize(sizes: List<Size>, longest: Int): Size {
        val within =
            sizes.filter {
                it.longest <= AT_MOST.longest && it.shortest <= AT_MOST.shortest
            }
        val wide = within.filter { sameShape(it.ratio, WIDE) }
        return wide.filter { it.longest >= longest }.minByOrNull { it.area }
            ?: wide.maxByOrNull { it.area }
            ?: within.maxByOrNull { it.area }
            ?: sizes.minBy { it.area }
    }

    private fun previewSize(sizes: List<Size>, frames: Size): Size =
        sizes
            .filter {
                sameShape(it.ratio, frames.ratio) &&
                    it.longest <= AT_MOST.longest &&
                    it.shortest <= AT_MOST.shortest
            }
            .maxByOrNull { it.area }
            ?: sizes.filter { it.shortest >= PREVIEW_AT_LEAST }.minByOrNull { it.area }
            ?: sizes.minBy { it.area }

    private fun sameShape(a: Double, b: Double) = abs(a - b) < SAME_SHAPE
}

/** The clockwise degrees a picture is turned to stand upright. */
internal object Upright {
    /**
     * For a camera mounted at [sensorOrientation], on a display turned [displayRotation] degrees
     * from its natural orientation. A front lens turns the other way, since the display turns
     * against what it faces.
     */
    fun degrees(sensorOrientation: Int, displayRotation: Int, lens: Lens): Int =
        when (lens) {
            Lens.BACK -> (sensorOrientation - displayRotation).mod(360)
            Lens.FRONT -> (sensorOrientation + displayRotation).mod(360)
        }
}
