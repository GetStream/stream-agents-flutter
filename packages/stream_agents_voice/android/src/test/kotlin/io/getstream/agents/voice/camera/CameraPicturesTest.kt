package io.getstream.agents.voice.camera

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

class CameraPicturesTest {
    private val wide = listOf(Size(640, 480), Size(1280, 720), Size(1920, 1080))

    private fun camera(id: String, lens: Lens) = CameraInfo(id, lens, 90, wide, wide)

    @Test
    fun `looks through the lens asked for, or the other one where there is none`() {
        val both = listOf(camera("0", Lens.BACK), camera("1", Lens.FRONT))
        assertEquals("1", CameraChooser.choose(both, Lens.FRONT, 1024)?.id)
        assertEquals("0", CameraChooser.choose(both.take(1), Lens.FRONT, 1024)?.id)
        assertNull(CameraChooser.choose(emptyList(), Lens.BACK, 1024))
    }

    @Test
    fun `shows the person the same shape the agent sees`() {
        val chosen = CameraChooser.choose(listOf(camera("0", Lens.BACK)), Lens.BACK, 1024)
        assertEquals(Size(1280, 720), chosen?.frameSize)
        assertEquals(Size(1280, 720), chosen?.previewSize)
    }

    @Test
    fun `is turned upright against the display, each lens its own way`() {
        assertEquals(90, Upright.degrees(90, 0, Lens.BACK))
        assertEquals(0, Upright.degrees(90, 90, Lens.BACK))
        assertEquals(180, Upright.degrees(270, 270, Lens.FRONT))
    }

    @Test
    fun `keeps the newest pictures, one for every interval, until it is cleared`() {
        var now = 0L
        val kept = KeptFrames(everyMs = 500, keep = 2, now = { now }, elapsed = { now })
        fun take() = kept.due()?.let { kept.keep(it, byteArrayOf()) }
        val first = assertNotNull(take())
        now = 499
        assertNull(take())
        now = 500
        val second = assertNotNull(take())
        now = 1000
        assertNotNull(take())
        assertNull(kept.get(first.id))
        assertNotNull(kept.get(second.id))

        now = 1500
        val due = assertNotNull(kept.due())
        kept.clear()
        assertNull(kept.keep(due, byteArrayOf()))
        assertNull(kept.get(second.id))
    }
}
