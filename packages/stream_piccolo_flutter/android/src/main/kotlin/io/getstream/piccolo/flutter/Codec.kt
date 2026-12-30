package io.getstream.piccolo.flutter

import io.getstream.piccolo.AudioDevice
import io.getstream.piccolo.AudioLevels
import io.getstream.piccolo.AudioRoute
import io.getstream.piccolo.AudioState
import io.getstream.piccolo.AutoSubscribePolicy
import io.getstream.piccolo.CallEvent
import io.getstream.piccolo.CallGrants
import io.getstream.piccolo.CallState
import io.getstream.piccolo.CallStats
import io.getstream.piccolo.ConnectionState
import io.getstream.piccolo.Participant
import io.getstream.piccolo.PiccoloAudioConfig
import io.getstream.piccolo.PiccoloAuth
import io.getstream.piccolo.PiccoloCallConfig
import io.getstream.piccolo.PiccoloCallState
import io.getstream.piccolo.Track
import io.getstream.piccolo.TransportKind

/** The plugin's messages: a configuration from a Dart map, and states and events to Dart maps. */
internal object Codec {
    fun callConfig(map: Map<*, *>, tokenProvider: () -> String): PiccoloCallConfig {
        val audio = map["audio"] as Map<*, *>
        return PiccoloCallConfig(
            url = map["url"] as String,
            callCid = map["callCid"] as String,
            auth = auth(map["auth"] as Map<*, *>, tokenProvider),
            caPem = (map["caPem"] as String?)?.toByteArray() ?: ByteArray(0),
            includeMetadata = map["includeMetadata"] as Boolean,
            unifiedSessionId = map["unifiedSessionId"] as String,
            watchNetwork = map["watchNetwork"] as Boolean,
            autoSubscribe =
                if (map["autoSubscribe"] == "none") AutoSubscribePolicy.None else AutoSubscribePolicy.All,
            audio = PiccoloAudioConfig(
                publish = audio["publish"] as Boolean,
                bitrate = (audio["bitrate"] as Number).toInt(),
                red = audio["red"] as Boolean,
                rtx = audio["rtx"] as Boolean,
                dtx = audio["dtx"] as Boolean,
                startMuted = audio["startMuted"] as Boolean,
                startOutputMuted = audio["startOutputMuted"] as Boolean,
                defaultRoute = route(audio["defaultRoute"] as String),
                voiceProcessing = audio["voiceProcessing"] as Boolean,
                echoCancellation = audio["echoCancellation"] as Boolean,
                manageAudioFocus = audio["manageAudioFocus"] as Boolean,
            ),
            maxRetries = (map["maxRetries"] as Number).toInt(),
            allowCrossHostMigrate = map["allowCrossHostMigrate"] as Boolean,
        )
    }

    fun route(name: String): AudioRoute =
        AudioRoute.entries.firstOrNull { it.name.equals(name, ignoreCase = true) } ?: AudioRoute.UNKNOWN

    fun state(state: PiccoloCallState): Map<String, Any?> = mapOf(
        "connection" to name(state.connection),
        "transport" to state.transport?.let(::name),
        "sessionId" to state.sessionId,
        "selfParticipantId" to state.selfParticipantId,
        "generation" to state.generation,
        "participants" to state.participants.map(::participant),
        "grants" to state.grants?.let(::grants),
        "stats" to stats(state.stats),
        "audio" to audio(state.audio),
    )

    fun event(event: CallEvent): Map<String, Any?> = when (event) {
        is CallEvent.StateChanged -> mapOf(
            "type" to "stateChanged",
            "from" to name(ConnectionState.parse(event.from)),
            "to" to name(ConnectionState.parse(event.to)),
        )
        is CallEvent.Attached -> mapOf(
            "type" to "attached",
            "sessionId" to event.sessionId,
            "selfParticipantId" to event.selfParticipantId,
            "epoch" to event.epoch,
            "startedAtUnix" to event.startedAtUnix,
            "e2eeEnabled" to event.e2eeEnabled,
            "generation" to event.generation,
            "url" to event.url,
            "transport" to TransportKind.parseOrNull(event.transport)?.let(::name),
            "mediaCapable" to event.mediaCapable,
        )
        is CallEvent.StateUpdated -> mapOf("type" to "callState", "state" to callState(event.state))
        is CallEvent.GrantsChanged -> mapOf("type" to "grantsChanged", "grants" to grants(event.grants))
        is CallEvent.RemoteMuted -> mapOf(
            "type" to "remoteMuted",
            "trackId" to event.mute.trackId,
            "reason" to event.mute.reason,
        )
        is CallEvent.CustomEvent -> mapOf(
            "type" to "customEvent",
            "name" to event.name,
            "data" to event.data,
        )
        is CallEvent.Closed -> mapOf(
            "type" to "closed",
            "code" to camelCase(event.code),
            "reason" to event.code,
        )
        is CallEvent.Error -> mapOf(
            "type" to "error",
            "code" to event.code,
            "message" to event.message,
        )
    }

    /** What is played as `rx` and the microphone as `tx`, the names the other platforms use. */
    fun levels(levels: AudioLevels?): Map<String, Any?> = mapOf(
        "rx" to (levels?.outRms ?: 0f).toDouble(),
        "tx" to (levels?.micRms ?: 0f).toDouble(),
    )

    private fun auth(map: Map<*, *>, tokenProvider: () -> String): PiccoloAuth = when (map["type"]) {
        "token" -> PiccoloAuth.token(map["token"] as String)
        "json" -> PiccoloAuth.json((map["fields"] as Map<*, *>).mapKeys { it.key.toString() })
        else -> PiccoloAuth.provider(tokenProvider)
    }

    private fun callState(state: CallState): Map<String, Any?> = mapOf(
        "epoch" to state.epoch,
        "version" to state.version,
        "truncated" to state.truncated,
        "total" to state.total,
        "anonymous" to state.anonymous,
        "pins" to state.pins,
        "participants" to state.participants.map(::participant),
    )

    private fun participant(participant: Participant): Map<String, Any?> = mapOf(
        "participantId" to participant.participantId,
        "backstage" to participant.backstage,
        "userId" to participant.userId,
        "sessionId" to participant.sessionId,
        "tracks" to participant.tracks.map(::track),
        "metadata" to participant.metadata?.let {
            mapOf(
                "name" to it.name,
                "image" to it.image,
                "roles" to it.roles,
                "joinedAtOffsetSeconds" to it.joinedAtOffsetSeconds,
                "custom" to it.custom,
            )
        },
    )

    private fun track(track: Track): Map<String, Any?> = mapOf(
        "trackId" to track.trackId,
        "trackType" to camelCase(track.trackType),
        "muted" to track.muted,
        "paused" to track.paused,
        "encodings" to track.encodings.map {
            mapOf(
                "codec" to it.codec,
                "payloadType" to it.payloadType,
                "rtxPayloadType" to it.rtxPayloadType,
                "redPayloadType" to it.redPayloadType,
                "clockRate" to it.clockRate,
                "channels" to it.channels,
                "dtx" to it.dtx,
                "fmtp" to it.fmtp.ifEmpty { null },
            )
        },
        "layers" to track.layers.map {
            mapOf(
                "ssrc" to unsigned(it.ssrc),
                "rtxSsrc" to unsigned(it.rtxSsrc),
                "rid" to it.rid.ifEmpty { null },
                "width" to it.width,
                "height" to it.height,
                "fps" to it.fps,
                "maxBitrateBps" to it.maxBitrateBps,
                "inactive" to it.inactive,
            )
        },
    )

    private fun grants(grants: CallGrants): Map<String, Any?> = mapOf(
        "canPublishAudio" to grants.canPublishAudio,
        "canPublishVideo" to grants.canPublishVideo,
        "canScreenshare" to grants.canScreenshare,
    )

    private fun stats(stats: CallStats): Map<String, Any?> = mapOf(
        "state" to name(stats.state),
        "transport" to stats.transport?.let(::name),
        "generation" to stats.generation,
        "quality" to name(stats.quality),
    )

    private fun audio(audio: AudioState): Map<String, Any?> = mapOf(
        "canPublish" to audio.canPublish,
        "isMuted" to audio.isMuted,
        "isOutputMuted" to audio.isOutputMuted,
        "route" to name(audio.route),
        "inputDevices" to audio.inputDevices.map(::device),
        "outputDevices" to audio.outputDevices.map(::device),
        "levels" to levels(audio.levels),
        "mutedParticipants" to audio.mutedParticipants.toList(),
    )

    private fun device(device: AudioDevice): Map<String, Any?> = mapOf(
        "id" to device.id,
        "name" to device.name,
        "kind" to name(device.kind),
        "route" to name(device.route),
    )

    private fun name(value: Enum<*>): String = value.name.lowercase()

    /** `call_ended` as Dart names it: `callEnded`. */
    private fun camelCase(snake: String): String =
        snake.split('_').mapIndexed { i, part -> if (i == 0) part else part.replaceFirstChar(Char::uppercase) }
            .joinToString("")

    /** An SSRC the library read into an `Int`, as the 32 bits without a sign that it is. */
    private fun unsigned(value: Int): Long = value.toLong() and 0xFFFFFFFFL
}
