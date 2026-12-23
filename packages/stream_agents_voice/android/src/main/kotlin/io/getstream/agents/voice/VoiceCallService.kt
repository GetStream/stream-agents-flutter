package io.getstream.agents.voice

import android.Manifest.permission.FOREGROUND_SERVICE_MICROPHONE
import android.Manifest.permission.RECORD_AUDIO
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log

/**
 * The foreground service a voice call runs in, so the call keeps its microphone while the app is in
 * the background. One for the process, running while any engine has a call. Main thread only.
 */
internal class VoiceCallService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            val notification = VoiceCallNotification.build(this)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                startForeground(
                    VoiceCallNotification.ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE,
                )
            } else {
                startForeground(VoiceCallNotification.ID, notification)
            }
            state = State.RUNNING
        } catch (e: RuntimeException) {
            // The app left the screen, or lost the microphone, since it asked for the service.
            Log.w(TAG, "A call may lose its microphone in the background: $e")
            state = State.STOPPED
        }
        if (holders.isEmpty()) state = State.STOPPED
        if (state == State.STOPPED) stopSelf()
        // A call does not outlive the process, so there is nothing to start again for.
        return START_NOT_STICKY
    }

    /** A call that went on after its app was swiped away would record with nobody to see it. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        holders.toList().forEach { it() }
    }

    override fun onDestroy() {
        state = State.STOPPED
        super.onDestroy()
    }

    private enum class State {
        STOPPED,
        STARTING,
        RUNNING,
    }

    companion object {
        private const val TAG = "StreamAgents"

        private var state = State.STOPPED

        /** What each engine with a call does when the app is swiped away. */
        private val holders = mutableSetOf<() -> Unit>()

        /** Runs the service for [holder], if it is not running yet. */
        fun start(context: Context, holder: () -> Unit) {
            holders += holder
            if (state != State.STOPPED) return
            if (!context.holds(RECORD_AUDIO) || !context.declares(FOREGROUND_SERVICE_MICROPHONE)) {
                return
            }
            val intent = Intent(context, VoiceCallService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                state = State.STARTING
            } catch (e: RuntimeException) {
                // Android 12 and later refuse one started while the app is not on the screen.
                Log.w(TAG, "A call may lose its microphone in the background: $e")
            }
        }

        /** Stops the service, unless another engine has a call. */
        fun stop(context: Context, holder: () -> Unit) {
            holders -= holder
            // Android ends an app that stops a service before it is in the foreground, so one that
            // is starting stops itself once it is.
            if (holders.isEmpty() && state == State.RUNNING) {
                state = State.STOPPED
                context.stopService(Intent(context, VoiceCallService::class.java))
            }
        }
    }
}
