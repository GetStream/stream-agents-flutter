package io.getstream.agents.voice

import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/** The notification [VoiceCallService] shows while a call is on. */
internal object VoiceCallNotification {
    const val ID = 0x5A6E7401
    private const val CHANNEL = "stream_agents_voice_call"

    fun build(context: Context): Notification {
        val builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                // Low, so it makes no sound: the call is on the screen when it appears.
                val channel =
                    NotificationChannel(
                        CHANNEL,
                        context.getString(R.string.stream_ai_voice_call_channel),
                        NotificationManager.IMPORTANCE_LOW,
                    )
                channel.setShowBadge(false)
                context.getSystemService(NotificationManager::class.java)
                    .createNotificationChannel(channel)
                Notification.Builder(context, CHANNEL)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
            }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return builder
            .setSmallIcon(R.drawable.stream_agents_ic_call)
            .setContentTitle(context.getString(R.string.stream_ai_voice_call_title))
            .setContentText(context.getString(R.string.stream_ai_voice_call_text))
            .setContentIntent(openApp(context))
            .setCategory(Notification.CATEGORY_CALL)
            .setOngoing(true)
            .build()
    }

    /**
     * Brings the app back as it is. Android does that only for the intent its task was started
     * with: the launcher's would put a second activity over a call in an app opened from a link.
     */
    private fun openApp(context: Context): PendingIntent? {
        val running =
            try {
                context.getSystemService(ActivityManager::class.java)
                    .appTasks.firstOrNull()?.taskInfo?.baseIntent
            } catch (_: RuntimeException) {
                // The task went away while it was read.
                null
            }
        val open =
            running?.let(::Intent)
                ?: context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: return null
        // Only this flag: one the app was started with may clear the task, and end the call.
        return PendingIntent.getActivity(
            context,
            0,
            open.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
