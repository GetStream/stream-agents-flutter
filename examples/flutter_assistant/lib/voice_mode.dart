import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';

import 'agent_chat.dart';
import 'permissions.dart';
import 'voice_screen.dart';

/// Talking to Juno in the conversation of [chat]: the call, and whether its screen covers the chat.
///
/// The call goes on while the person is in the chat, so what ends it is followed here rather than
/// on its [VoiceScreen].
class VoiceMode extends ChangeNotifier with WidgetsBindingObserver {
  /// Creates the [VoiceMode] of [chat], on its own [AgentChat.voice] unless given a [voice].
  VoiceMode(this.chat, {@visibleForTesting VoiceController? voice}) : voice = voice ?? chat.voice {
    WidgetsBinding.instance.addObserver(this);
    this.voice.addListener(_onVoiceChanged);
    this.voice.failure.addListener(_onFailure);
  }

  final AgentChat chat;

  /// The call, on the chat's own session: Juno joins it with everything said so far.
  final VoiceController voice;

  Route<void>? _screen;
  AgentSession? _session;
  StreamSubscription<Conversation>? _conversation;
  var _isDisposed = false;

  /// Whether the call's screen covers the chat.
  bool get isScreenOpen => _screen != null;

  /// Whether the call is over and its screen on its way out, with nothing left to do on it.
  bool get isLeavingScreen => !isScreenOpen && !voice.isJoined.value && !voice.isStarting.value;

  /// The permission the person denied, which they give in Settings.
  Permission? get refused => _refused;
  Permission? _refused;

  /// The failure that came of the camera not being allowed.
  AgentsException? get cameraFailure => _cameraFailure;
  AgentsException? _cameraFailure;

  /// Tells one try at the call from the next: each asks for the microphone and starts again.
  int get attempt => _attempt;
  var _attempt = 0;

  /// Shows the call's screen, which starts a call unless one is on.
  ///
  /// Going back from it leaves a call that is still connecting, or that failed. One that is on goes
  /// on, with the bar over the chat.
  Future<void> openScreen(BuildContext context) async {
    if (isScreenOpen) return;
    // What came in while the person was in the chat.
    voice.chatOpened();
    final screen = MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => VoiceScreen(mode: this),
    );
    _screen = screen;
    notifyListeners();
    await Navigator.of(context).push(screen);
    if (_isDisposed) return;
    _screen = null;
    // However the person went back to the chat, such as with the system's back button.
    voice.chatOpened();
    if (!voice.isJoined.value) {
      _refused = null;
      _cameraFailure = null;
      unawaited(voice.hangUp());
    }
    notifyListeners();
  }

  /// Goes back to the chat, once: the agent ending the call can be heard more than once, and the
  /// person may already be on their way back.
  void closeScreen() {
    final screen = _screen;
    if (screen == null || !screen.isActive) return;
    screen.navigator!
      ..popUntil((other) => other == screen)
      ..pop();
  }

  /// Leaves the call and goes back to the chat.
  void hangUp() {
    unawaited(voice.hangUp());
    closeScreen();
  }

  /// Asks for the microphone, before a call.
  Future<bool> requestMicrophone() async {
    final isAllowed = await Permissions.allOf([Permission.microphone], needed: true);
    if (!_isDisposed) _setRefused(isAllowed ? null : Permission.microphone);
    return isAllowed;
  }

  void _setRefused(Permission? permission) {
    if (permission == _refused) return;
    _refused = permission;
    notifyListeners();
  }

  void _onVoiceChanged() {
    final session = voice.voiceSession?.session;
    // Juno ending the conversation ends the call.
    if (session?.state is Ended) return hangUp();
    if (!identical(session, _session)) {
      _session = session;
      unawaited(_conversation?.cancel());
      _conversation = session == null ? null : _followLeaving(session);
    }
    // With its screen closed, nothing offers to join again a call that went by itself.
    final isActive = voice.isJoined.value || voice.isStarting.value;
    if (session != null && !isActive && !isScreenOpen) unawaited(voice.hangUp());
  }

  /// Voice stopped, here or on another device, carries the conversation on in writing: leave the
  /// call Juno left. Only leaving counts, not a call Juno is not on yet.
  StreamSubscription<Conversation> _followLeaving(AgentSession session) {
    var wasOnCall = session.isOnCall;
    return session.conversation.stream.listen((conversation) {
      final left = wasOnCall && !conversation.isOnCall;
      wasOnCall = conversation.isOnCall;
      if (left) hangUp();
    });
  }

  /// Tells a camera that is not allowed from what else can go wrong on the call.
  Future<void> _onFailure() async {
    final failure = voice.failure.value;
    if (failure == null || !voice.isJoined.value) return;
    // What WebRTC calls a microphone or a camera the person did not allow.
    if (!failure.message.contains('NotAllowedError')) return;
    if (await Permissions.has([Permission.camera]) || _isDisposed) return;
    _cameraFailure = failure;
    _refused = Permission.camera;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_permissionsChanged());
  }

  /// Looks at the permissions again once the app is back, such as from Settings or from the
  /// system's own question.
  Future<void> _permissionsChanged() async {
    final refused = _refused;
    if (refused != null) {
      if (!await Permissions.has([refused]) || _isDisposed || _refused != refused) return;
      if (refused == Permission.microphone) _attempt++;
      return _setRefused(null);
    }
    if (!voice.isJoined.value && !voice.isStarting.value) return;
    if (await Permissions.has([Permission.microphone]) || _isDisposed) return;
    // Refused in the system's question, which came as the call started: there is no call without
    // the microphone. Leaving it here is not Juno leaving, which closes the screen.
    unawaited(_conversation?.cancel());
    _conversation = null;
    await voice.hangUp();
    if (_isDisposed) return;
    _attempt++;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    voice.removeListener(_onVoiceChanged);
    voice.failure.removeListener(_onFailure);
    unawaited(_conversation?.cancel());
    super.dispose();
  }
}
