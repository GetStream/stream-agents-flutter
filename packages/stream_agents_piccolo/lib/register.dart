/// For an app with more than one package that carries voice calls, to pick PiccoloRTC. An app
/// with `stream_agents_piccolo` alone needs nothing from here.
library;

import 'package:stream_agents_voice_internal/engine.dart';

import 'src/rtc/call/make_piccolo_voice_call.dart';

/// Has the voice calls made from now on go over PiccoloRTC, whatever carried them before.
///
/// PiccoloRTC is for Android and iOS apps: anywhere else, joining a call then fails with a
/// `ConfigurationException`.
void streamAgentsPiccoloRegister() => VoiceCallBuilder.make = makePiccoloVoiceCall;
