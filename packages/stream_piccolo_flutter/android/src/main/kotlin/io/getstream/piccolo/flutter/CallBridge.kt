package io.getstream.piccolo.flutter

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.getstream.piccolo.PiccoloCall
import java.util.concurrent.CompletableFuture
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * One [PiccoloCall] and what connects it to Dart.
 *
 * Made and used on the main thread. Joining and leaving run on the bridge's own thread, since
 * leaving waits for the call to close.
 */
internal class CallBridge(
    private val callId: Int,
    config: Map<*, *>,
    context: Context,
    /** Sends a message to Dart's event stream. Called on the main thread. */
    private val emit: (Map<String, Any?>) -> Unit,
    /** Asks Dart for a token. Called on the main thread, as is the answer. */
    private val requestToken: (callId: Int, answer: (String?) -> Unit) -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor { task ->
        Thread(task, "piccolo-flutter-call").apply { isDaemon = true }
    }

    @Volatile private var detached = false
    private var leaving = false
    private var stateSeq = 0L

    private val call = PiccoloCall(Codec.callConfig(config, ::fetchToken), context)

    private val stopListening = listOf(
        call.onCallEvent { event -> onMain { send("event", Codec.event(event)) } },
        // The state is read when it is sent, so that states reach Dart in the order they were in.
        call.onState { onMain { send("state", state()) } },
    )

    /**
     * The call's state now, numbered. A command's answer and the event stream do not reach Dart in
     * the order they were sent in, and the number tells Dart which state is the newer one.
     */
    fun state(): Map<String, Any?> = Codec.state(call.state) + ("seq" to ++stateSeq)

    fun levels(): Map<String, Any?> = Codec.levels(call.audio.levels) + ("callId" to callId)

    fun join(result: MethodChannel.Result) {
        if (leaving) return result.error("closed", "The call was left.", null)
        worker.execute {
            val attached = try {
                call.joinAsync()
            } catch (error: Throwable) {
                CompletableFuture<Any>().apply { completeExceptionally(error) }
            }
            attached.whenComplete { _, error ->
                onMain {
                    if (error == null) {
                        result.success(state())
                    } else {
                        result.error("join_failed", error.message, null)
                    }
                }
            }
        }
    }

    /** Leaves, and stops talking to Dart once the events of the leave have gone there. */
    fun leave(result: MethodChannel.Result, onLeft: () -> Unit) {
        if (leaving) return result.success(state())
        leaving = true
        worker.execute {
            val error = runCatching { call.leave() }.exceptionOrNull()
            main.post {
                val state = state()
                detach()
                onLeft()
                if (error == null) result.success(state) else result.error("leave_failed", error.message, null)
            }
        }
        worker.shutdown()
    }

    /** Leaves without a word to Dart, for a call whose Dart side is gone. */
    fun dispose() {
        detach()
        if (leaving) return
        leaving = true
        worker.execute { runCatching { call.leave() } }
        worker.shutdown()
    }

    /** Runs a command of the call and answers with the state it left the call in. */
    fun handle(method: MethodCall, result: MethodChannel.Result) {
        when (method.method) {
            "networkChanged" -> call.networkChanged()
            "send" -> return result.success(
                call.send(
                    method.argument<String>("name")!!,
                    method.argument<ByteArray>("data")!!,
                    method.argument<Boolean>("reliable")!!,
                ),
            )
            "setMuted" -> call.audio.setMuted(method.argument<Boolean>("muted")!!)
            "setOutputMuted" -> call.audio.setOutputMuted(method.argument<Boolean>("muted")!!)
            "setRoute" -> call.audio.setRoute(Codec.route(method.argument<String>("route")!!))
            "setInputDevice" -> call.audio.setInputDevice(method.argument<String>("id"))
            "setOutputDevice" -> call.audio.setOutputDevice(method.argument<String>("id"))
            "setEchoCancellation" -> call.audio.setEchoCancellation(method.argument<Boolean>("enabled")!!)
            "setParticipantMuted" -> call.audio.setParticipantMuted(
                method.argument<String>("sessionId")!!,
                method.argument<Boolean>("muted")!!,
            )
            else -> return result.notImplemented()
        }
        result.success(state())
    }

    private fun detach() {
        detached = true
        stopListening.forEach { it() }
    }

    private fun send(kind: String, payload: Map<String, Any?>) {
        if (!detached) emit(mapOf("callId" to callId, kind to payload))
    }

    /** The library's token provider, on its token thread: asks Dart and waits for the answer. */
    private fun fetchToken(): String {
        val token = CompletableFuture<String>()
        main.post {
            if (detached) {
                token.complete("")
            } else {
                requestToken(callId) { token.complete(it.orEmpty()) }
            }
        }
        return try {
            token.get(TOKEN_WAIT_SECONDS, TimeUnit.SECONDS)
        } catch (_: Exception) {
            ""
        }
    }

    private fun onMain(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) block() else main.post(block)
    }

    private companion object {
        const val TOKEN_WAIT_SECONDS = 10L
    }
}
