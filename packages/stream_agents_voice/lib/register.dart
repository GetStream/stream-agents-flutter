/// For an app with more than one package that carries voice calls, to pick WebRTC. An app with
/// `stream_agents_voice` alone needs nothing from here.
library;

import 'package:stream_agents_voice_internal/engine.dart';

import 'src/rtc/call/make_sfu_call.dart';

/// Has the voice calls made from now on go over WebRTC, whatever carried them before.
void streamAgentsVoiceRegister() => VoiceCallBuilder.make = makeSfuCall;
