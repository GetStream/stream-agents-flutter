import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:stream_core_flutter/core.dart';

import 'agent_chat.dart';
import 'brand_theme.dart';
import 'permissions.dart';

/// Talking to Juno, full screen, in the conversation that was open: the SDK's [VoiceView].
///
/// Backed by [VoiceController] (`chat.voice`), which starts voice on the chat's own session,
/// tracks smoothed speaker activity, speech-paced captions, live generated UI turns, camera feed,
/// and tool approvals, and hands cleanly back to chat on leave.
class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key, required this.chat});

  /// The open conversation whose attached [VoiceController] drives this call.
  final AgentChat chat;

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> with WidgetsBindingObserver {
  /// The permission the person denied, which they give in Settings.
  Permission? _refused;

  /// The failure that came of the camera not being allowed.
  AgentsException? _cameraFailure;

  /// Tells one try at the call from the next: each asks for the microphone and starts again.
  var _attempt = 0;

  VoiceController get _voice => widget.chat.voice;

  /// Follows whether the agent is on the call, once the call's session is known.
  StreamSubscription<Conversation>? _onCall;

  /// Shows the UI of what Juno says on the call, for as long as the call screen is open.
  ///
  /// A host of its own: the call passes it the live turn alone, which would clear the UI of the
  /// chat's other replies from the chat's host.
  late final AIUIHost _ui = widget.chat.makeUI();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _voice.addListener(_onVoiceChanged);
    _voice.failure.addListener(_onFailure);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_permissionsChanged());
  }

  void _onVoiceChanged() {
    final session = _voice.voiceSession?.session;
    // The agent ending the conversation closes voice mode and returns to chat.
    if (session?.state is Ended) _close();
    // Voice stopped, here or on another device, carries the conversation on in writing: go back
    // to it. Only the agent leaving counts, not the call's session arriving.
    if (session != null && _onCall == null) {
      var wasOnCall = session.isOnCall;
      _onCall = session.conversation.stream.listen((conversation) {
        final left = wasOnCall && !conversation.isOnCall;
        wasOnCall = conversation.isOnCall;
        if (left) _close();
      });
    }
  }

  /// Tells a camera that is not allowed from what else can go wrong on the call.
  Future<void> _onFailure() async {
    final failure = _voice.failure.value;
    if (failure == null || !_voice.isJoined.value) return;
    // What WebRTC calls a microphone or a camera the person did not allow.
    if (!failure.message.contains('NotAllowedError')) return;
    if (await Permissions.has([Permission.camera]) || !mounted) return;
    setState(() {
      _refused = Permission.camera;
      _cameraFailure = failure;
    });
  }

  /// Looks at the permissions again once the app is back, such as from Settings or from the
  /// system's own question.
  Future<void> _permissionsChanged() async {
    final refused = _refused;
    if (refused != null) {
      if (!await Permissions.has([refused]) || !mounted || _refused != refused) return;
      setState(() {
        _refused = null;
        if (refused == Permission.microphone) _attempt++;
      });
      return;
    }
    if (!_voice.isJoined.value && !_voice.isStarting.value) return;
    if (await Permissions.has([Permission.microphone]) || !mounted) return;
    // Refused in the system's question, which came as the call started: there is no call without
    // the microphone. Leaving it here is not Juno leaving, which closes the screen.
    final leaving = _onCall;
    _onCall = null;
    await leaving?.cancel();
    await _voice.hangUp();
    if (mounted) setState(() => _attempt++);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _voice.removeListener(_onVoiceChanged);
    _voice.failure.removeListener(_onFailure);
    unawaited(_onCall?.cancel());
    _ui.dispose();
    unawaited(_voice.hangUp());
    super.dispose();
  }

  Future<bool> _requestMicrophone() async {
    final isAllowed = await Permissions.allOf([Permission.microphone], needed: true);
    if (mounted) setState(() => _refused = isAllowed ? null : Permission.microphone);
    return isAllowed;
  }

  /// Goes back to the chat, once: the agent ending the call can be heard more than once, and
  /// the person may already be on their way back.
  void _close() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    // The conversation may be open over the call.
    Navigator.of(context)
      ..popUntil((other) => other == route)
      ..pop();
  }

  void _openChat() => unawaited(
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.streamColorScheme.backgroundApp,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _CallChat(chat: widget.chat),
    ),
  );

  Widget _error(BuildContext context, AgentsException error) {
    final isCamera = identical(error, _cameraFailure);
    // The camera was allowed since.
    if (isCamera && _refused != Permission.camera) return const SizedBox.shrink();
    return Column(
      children: [
        Text(
          isCamera
              ? 'Showing Juno the camera needs the camera.'
              : voiceFailureMessage(error, VoiceTranslations.of(context)),
          textAlign: TextAlign.center,
          style: context.streamTextTheme.metadataDefault.copyWith(
            color: context.streamColorScheme.accentError,
          ),
        ),
        if (isCamera)
          StreamButton(
            onPressed: Permissions.openSettings,
            type: .ghost,
            size: .small,
            child: const Text('Open settings'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoiceTranslationsScope(
        translations: const _JunoVoiceTranslations(),
        child: AgentChatScope(
          chat: widget.chat,
          child: BrandThemeScope(
            child: Stack(
              children: [
                VoiceView(
                  key: ValueKey(_attempt),
                  voice: _voice,
                  autoStart: true,
                  showCamera: true,
                  ui: _ui,
                  onRequestPermission: _requestMicrophone,
                  onOpenChat: _openChat,
                  onHangUp: _close,
                  errorBuilder: (context, error, _) => _error(context, error),
                  controlsBuilder: _refused == Permission.microphone
                      ? (context, _) => StreamButton(
                          onPressed: Permissions.openSettings,
                          child: const Text('Open settings'),
                        )
                      : null,
                ),
                _BackToChat(voice: _voice, onPressed: _close),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The way out of a call that is not on, which has no button to hang up.
class _BackToChat extends StatelessWidget {
  const _BackToChat({required this.voice, required this.onPressed});

  final VoiceController voice;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListenableBuilder(
      listenable: Listenable.merge([voice.isStarting, voice.isJoined]),
      builder: (context, _) => voice.isStarting.value || voice.isJoined.value
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.all(12),
              child: StreamButton.icon(
                style: .secondary,
                type: .ghost,
                tooltip: 'Back to chat',
                onPressed: onPressed,
                icon: Icon(context.streamIcons.xmark),
              ),
            ),
    ),
  );
}

/// The conversation over the call, to read while the call goes on under it.
class _CallChat extends StatefulWidget {
  const _CallChat({required this.chat});

  final AgentChat chat;

  @override
  State<_CallChat> createState() => _CallChatState();
}

class _CallChatState extends State<_CallChat> {
  // The chat under the call shows the same replies through its own host.
  late final AIUIHost _ui = widget.chat.makeUI();

  @override
  void dispose() {
    _ui.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AgentChatScope(
    chat: widget.chat,
    child: BrandThemeScope(
      child: MessageList(controller: widget.chat.controller, ui: _ui, showReplyActions: false),
    ),
  );
}

/// The SDK's texts, in Juno's name.
class _JunoVoiceTranslations extends DefaultVoiceTranslations {
  const _JunoVoiceTranslations();

  @override
  String get assistant => 'Juno';

  @override
  String get microphonePermissionRequired => 'Talking to Juno needs the microphone.';

  @override
  String get speechRecognitionFailed =>
      "Juno can't hear you right now: speech recognition isn't working.";

  @override
  String get modelFailed => "Juno can't answer right now: its model isn't working.";

  @override
  String get voiceSynthesisFailed => "Juno can't speak right now: its voice isn't working.";

  @override
  String get agentFailed => "Something went wrong on Juno's side.";
}
