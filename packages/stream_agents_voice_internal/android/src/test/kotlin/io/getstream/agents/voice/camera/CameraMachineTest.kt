package io.getstream.agents.voice.camera

import android.hardware.camera2.CameraDevice
import io.getstream.agents.voice.camera.CameraMachine.Command
import io.getstream.agents.voice.camera.CameraMachine.Event
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class CameraMachineTest {
    private val machine = CameraMachine()
    private val back = Event.Start("0", Lens.BACK)
    private val front = Event.Start("1", Lens.FRONT)

    /** What the machine does for [events], without what it only reports. */
    private fun does(vararg events: Event) =
        events.flatMap(machine::on).filter { it !is Command.Report }

    private fun reports(vararg events: Event) =
        events.flatMap(machine::on).filterIsInstance<Command.Report>().map { it.state }

    @Test
    fun `turns on and off`() {
        assertEquals(
            listOf(Command.Open("0"), Command.Configure, Command.StartRepeating),
            does(back, Event.Opened, Event.Configured),
        )
        assertEquals(listOf(Command.Close), does(Event.Stop, Event.Closed))
        assertTrue(machine.idle)
    }

    @Test
    fun `closes the camera that opens after it was stopped`() {
        does(back)
        assertEquals(listOf(CameraState.Off), reports(Event.Stop))
        assertEquals(listOf(Command.Close), does(Event.Opened))
    }

    @Test
    fun `opens the other lens once the first has closed`() {
        does(back, Event.Opened, Event.Configured)
        assertEquals(listOf(Command.Close), does(front))
        assertEquals(listOf(Command.Open("1")), does(Event.Closed))
        assertEquals(listOf(CameraState.On(Lens.FRONT)), reports(Event.Opened, Event.Configured))
    }

    @Test
    fun `changes lens while the first is still opening, and back again`() {
        does(back, front)
        assertEquals(listOf(Command.Close, Command.Open("1")), does(Event.Opened, Event.Closed))
        does(back, front)
        assertEquals(listOf(Command.Configure), does(Event.Opened))
    }

    @Test
    fun `stays off when it is stopped while changing lens`() {
        does(back, Event.Opened, Event.Configured, front)
        assertEquals(emptyList(), does(Event.Stop, Event.Closed))
        assertTrue(machine.idle)
    }

    @Test
    fun `closes a camera that fails and says why once`() {
        does(back, Event.Opened, Event.Configured)
        val inUse = Event.Error(CameraDevice.StateCallback.ERROR_CAMERA_IN_USE)
        assertEquals(
            listOf<CameraState>(CameraState.Failed(CameraFailure.IN_USE)),
            reports(inUse, Event.Disconnected, Event.Closed),
        )
    }
}
